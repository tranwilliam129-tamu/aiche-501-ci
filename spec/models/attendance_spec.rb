require "rails_helper"

RSpec.describe Attendance, type: :model do
  it "belongs to a member" do
    association = described_class.reflect_on_association(:member)
    expect(association.macro).to eq(:belongs_to)
  end

  it "belongs to an event" do
    association = described_class.reflect_on_association(:event)
    expect(association.macro).to eq(:belongs_to)
  end
end