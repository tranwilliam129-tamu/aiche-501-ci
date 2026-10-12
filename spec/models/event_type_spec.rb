require "rails_helper"

RSpec.describe EventType, type: :model do
  include_context "sample records"

  it "[A5T-17][Rainy day] trims names, preserves their display spelling, and rejects duplicates" do
    type = described_class.create!(name: " Research Panel ")

    expect(type.name).to eq("Research Panel")
    expect(described_class.new(name: "research panel")).not_to be_valid
    expect(described_class.new(name: "\t ")).not_to be_valid
  end

  it "[A5T-17][Sunny day] resolves typed names without creating duplicates or writing during lookup" do
    type = event.event_type

    expect(described_class.from_name("  #{type.name.upcase}  ")).to eq(type)
    expect { described_class.from_name("New category") }.not_to change(described_class, :count)
    expect(described_class.from_name("New category")).to be_new_record
    expect(described_class.from_name(" ")).to be_nil
    expect(described_class.from_name(nil)).to be_nil
  end

  it "[A5T-17][Rainy day] enforces case-insensitive uniqueness even without model validation" do
    type = described_class.create!(name: "Research Panel")
    other_type = described_class.create!(name: "Other Panel")

    expect do
      described_class.transaction(requires_new: true) { other_type.update_column(:name, type.name.upcase) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "[A5T-17][Rainy day] rejects blank names at the database level" do
    type = event.event_type

    expect do
      described_class.transaction(requires_new: true) { type.update_column(:name, "") }
    end.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "[A5T-17][Rainy day] protects referenced types in the model and the database" do
    type = event.event_type

    expect(type.events).to include(event)
    expect(type.destroy).to be(false)
    expect(type.errors[:base]).not_to be_empty
    expect do
      described_class.transaction(requires_new: true) { type.delete }
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "[A5T-17][Sunny day] allows deleting an unused type" do
    type = described_class.create!(name: "Research Panel")

    expect { type.destroy! }.to change(described_class, :count).by(-1)
  end
end
