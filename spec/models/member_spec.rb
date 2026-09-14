require "rails_helper"

RSpec.describe Member, type: :model do
  it "has many attendances" do
    association = described_class.reflect_on_association(:attendances)
    expect(association.macro).to eq(:has_many)
  end
end