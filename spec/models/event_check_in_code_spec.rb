require "rails_helper"

RSpec.describe "Event check-in code storage", type: :model do
  include_context "sample records"

  it "allows events without a code but never accepts a blank submission" do
    expect(event.check_in_code).to be_nil
    expect(event).to be_valid
    expect(event.valid_check_in_code?(nil)).to be(false)
    expect(event.valid_check_in_code?("")).to be(false)
  end

  it "rejects malformed saved codes in the model and database" do
    [ "", "short", "abcd2345", "ABCD 234", "ABCD234\n" ].each do |code|
      event.check_in_code = code
      expect(event).not_to be_valid
      expect do
        Event.transaction(requires_new: true) { event.update_column(:check_in_code, code) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      event.reload
    end
  end

  it "enforces distinct codes for different events in the database" do
    event.update!(check_in_code: "ABCD2345")
    other_event
    expect do
      Event.transaction(requires_new: true) { other_event.update_column(:check_in_code, event.check_in_code) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "skips a code already used by another event and the previous code when replacing" do
    event.update!(check_in_code: "ABCD2345")
    other_event.update!(check_in_code: "EFGH6789")
    allow(SecureRandom).to receive(:alphanumeric).with(8).and_return("ABCD2345", "EFGH6789", "JKLM2345")

    expect(event.generate_check_in_code!(replace: true)).to eq("JKLM2345")
    expect(event.reload.check_in_code).to eq("JKLM2345")
  end

  it "retries a database collision without leaving the transaction unusable" do
    other_event.update!(check_in_code: "ABCD2345")
    allow(Event).to receive(:exists?).and_call_original
    allow(Event).to receive(:exists?).with(check_in_code: "ABCD2345").and_return(false)
    allow(SecureRandom).to receive(:alphanumeric).with(8).and_return("ABCD2345", "EFGH6789")

    expect(event.generate_check_in_code!).to eq("EFGH6789")
    expect(event.reload.check_in_code).to eq("EFGH6789")
  end

  it "reloads stale event instances so repeated generation cannot replace a newly generated code" do
    stale_event = Event.find(event.id)
    code = event.generate_check_in_code!

    expect(stale_event.generate_check_in_code!).to eq(code)
    expect(event.reload.check_in_code).to eq(code)
  end

  it "filters codes from request logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter("check_in_code" => "ABCD2345")).to eq("check_in_code" => "[FILTERED]")
  end
end
