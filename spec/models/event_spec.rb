require "rails_helper"

RSpec.describe Event, type: :model do
  include_context "sample records"

  it "has many attendances" do
    association = described_class.reflect_on_association(:attendances)
    expect(association.macro).to eq(:has_many)
  end

  it "has members through attendance records" do
    event.attendances.create!(member: member)

    expect(event.members).to contain_exactly(member)
  end

  it "requires event details but allows an optional description" do
    blank_event = described_class.new
    expect(blank_event).not_to be_valid
    expect(blank_event.errors.attribute_names).to include(:name, :date, :event_type, :location)

    event.description = nil
    expect(event).to be_valid
  end
end
