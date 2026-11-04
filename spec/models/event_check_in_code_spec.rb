require "rails_helper"

RSpec.describe "Event check-in code storage", type: :model do
  include_context "sample records"

  it "[A5T-26][Rainy day] allows events without a code but never accepts a blank submission" do
    expect(event.check_in_code).to be_nil
    expect(event).to be_valid
    expect(event.valid_check_in_code?(nil)).to be(false)
    expect(event.valid_check_in_code?("")).to be(false)
  end

  it "[A5T-25][Rainy day] rejects malformed saved codes in the model and database" do
    [ "", "ABC", "A" * 33, "ABCD 234", "ABCD!234" ].each do |code|
      event.check_in_code = code
      expect(event).not_to be_valid
      expect do
        Event.transaction(requires_new: true) { event.update_column(:check_in_code, code) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      event.reload
    end
  end

  it "[A5T-25][Rainy day] enforces distinct codes for different events in the database" do
    event.update!(check_in_code: "ABCD2345")
    other_event
    expect do
      Event.transaction(requires_new: true) { other_event.update_column(:check_in_code, event.check_in_code) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "[A5T-25][Sunny day] normalizes chosen codes and accepts both numeric codes and longer workshop names" do
    [ "2026", " Microsoft-2026 \n", "A" * 32 ].each do |code|
      event.update!(check_in_code: code)
      expect(event.reload.check_in_code).to eq(code.strip.upcase)
      expect(event.valid_check_in_code?(code.downcase)).to be(true)
    end
  end

  it "[A5T-25][Rainy day] rejects another event's code regardless of case while allowing an unchanged code" do
    event.update!(check_in_code: "WORKSHOP26")
    expect(event).to be_valid
    other_event.check_in_code = "workshop26"
    expect(other_event).not_to be_valid
    expect(other_event.errors[:check_in_code]).to include("is already used by another event. Choose a different code")
  end

  it "[A5T-25][Rainy day] requires canonical uppercase storage even when model normalization is bypassed" do
    expect do
      Event.transaction(requires_new: true) do
        Event.connection.execute("UPDATE events SET check_in_code = 'workshop26' WHERE id = #{event.id}")
      end
    end.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "[A5T-25][Sunny day] filters codes from request logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter("check_in_code" => "ABCD2345")).to eq("check_in_code" => "[FILTERED]")
  end
end
