require "rails_helper"

RSpec.describe Role, type: :model do
  include_context "sample records"

  it "normalizes names and rejects case-insensitive duplicates" do
    role = described_class.create!(name: " Treasurer ")

    expect(role.name).to eq("treasurer")
    expect(described_class.new(name: "TREASURER")).not_to be_valid
    expect(described_class.new(name: "  ")).not_to be_valid
  end

  it "enforces case-insensitive uniqueness even without model validation" do
    role = described_class.create!(name: "treasurer")

    expect do
      described_class.transaction(requires_new: true) { role.update_column(:name, "MEMBER") }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "rejects blank names at the database level" do
    expect do
      described_class.transaction(requires_new: true) { member_role.update_column(:name, " ") }
    end.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "protects assigned roles in the model and the database" do
    member

    expect(member_role.members).to include(member)
    expect(member_role.destroy).to be(false)
    expect(member_role.errors[:base]).not_to be_empty
    expect do
      described_class.transaction(requires_new: true) { member_role.delete }
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "allows deleting an unused role" do
    role = described_class.create!(name: "treasurer")

    expect { role.destroy! }.to change(described_class, :count).by(-1)
  end
end
