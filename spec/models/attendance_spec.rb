require "rails_helper"

RSpec.describe Attendance, type: :model do
  include_context "sample records"

  it "belongs to a member" do
    association = described_class.reflect_on_association(:member)
    expect(association.macro).to eq(:belongs_to)
  end

  it "belongs to an event" do
    association = described_class.reflect_on_association(:event)
    expect(association.macro).to eq(:belongs_to)
  end

  it "[A5T-26][Rainy day] rejects a second attendance for the same member and event" do
    described_class.create!(member: member, event: event)
    duplicate = described_class.new(member: member, event: event)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:member_id]).to include("has already checked in to this event")
  end

  it "[A5T-26][Rainy day] enforces uniqueness in the database even if validation is skipped" do
    described_class.create!(member: member, event: event)
    duplicate = described_class.new(member: member, event: event)

    expect do
      described_class.transaction(requires_new: true) { duplicate.save!(validate: false) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "[A5T-26][Sunny day] allows different members at one event and the same member at another event" do
    described_class.create!(member: member, event: event)

    expect(described_class.new(member: other_member, event: event)).to be_valid
    expect(described_class.new(member: member, event: other_event)).to be_valid
  end

  it "[A5T-26][Rainy day] requires an existing member and event" do
    expect(described_class.new).not_to be_valid
  end
end
