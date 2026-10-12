require "rails_helper"

RSpec.describe Member, type: :model do
  include_context "sample records"

  it "requires a role and supports assigning a different existing role" do
    officer = Role.find_or_create_by!(name: "officer")
    member.update!(role: officer)
    expect(member.reload.role).to eq(officer)

    member.role = nil
    expect(member).not_to be_valid
    expect(member.errors[:role]).not_to be_empty
  end

  it "requires an existing role even when validation is bypassed" do
    member

    expect do
      described_class.transaction(requires_new: true) { member.update_column(:role_id, nil) }
    end.to raise_error(ActiveRecord::NotNullViolation)
    expect do
      described_class.transaction(requires_new: true) { member.update_column(:role_id, -1) }
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "has many attendances" do
    association = described_class.reflect_on_association(:attendances)
    expect(association.macro).to eq(:has_many)
  end

  it "has events through attendance records" do
    member.attendances.create!(event: event)

    expect(member.events).to contain_exactly(event)
  end

  it "[A5T-15][Rainy day] normalizes email and rejects duplicates" do
    other_member.email = "  #{member.email.upcase}  "

    expect(other_member.email).to eq("alex.morgan@example.com")
    expect(other_member).not_to be_valid
    expect(other_member.errors[:email]).to include("has already been taken")
  end

  it "[A5T-15][Sunny day] allows email-only profiles without placeholder information" do
    person = described_class.create!(email: "incomplete@example.com", role: member_role)

    expect(person).to have_attributes(first_name: nil, last_name: nil, major: nil, classification: nil)
    expect(person.full_name).to eq("")
  end

  it "[A5T-15][Rainy day] requires a valid email" do
    member = described_class.new(email: "invalid")

    expect(member).not_to be_valid
    expect(member.errors.attribute_names).to include(:email)
    expect(member.errors.attribute_names).not_to include(:first_name, :last_name, :major, :classification)
  end

  it "[A5T-15][Rainy day] enforces unique Google IDs in both validation and the database" do
    member.update!(google_uid: "google-123")
    other_member.google_uid = member.google_uid
    expect(other_member).not_to be_valid
    expect do
      described_class.transaction(requires_new: true) { other_member.update_column(:google_uid, member.google_uid) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "[A5T-15][Rainy day] rejects unnormalized emails in writes that bypass validation" do
    member
    expect do
      described_class.transaction(requires_new: true) do
        described_class.connection.execute("UPDATE members SET email = 'Mixed@EXAMPLE.com ' WHERE id = #{member.id}")
      end
    end.to raise_error(ActiveRecord::StatementInvalid)
  end
end
