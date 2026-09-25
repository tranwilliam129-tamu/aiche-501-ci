require "rails_helper"

RSpec.describe Member, type: :model do
  include_context "sample records"

  it "has many attendances" do
    association = described_class.reflect_on_association(:attendances)
    expect(association.macro).to eq(:has_many)
  end

  it "has events through attendance records" do
    member.attendances.create!(event: event)

    expect(member.events).to contain_exactly(event)
  end

  it "normalizes email and rejects duplicates" do
    other_member.email = "  #{member.email.upcase}  "

    expect(other_member.email).to eq("alex.morgan@example.com")
    expect(other_member).not_to be_valid
    expect(other_member.errors[:email]).to include("has already been taken")
  end

  it "requires the basic member details and a valid email" do
    member = described_class.new(email: "invalid")

    expect(member).not_to be_valid
    expect(member.errors.attribute_names).to include(:first_name, :last_name, :email, :major, :classification)
  end
end
