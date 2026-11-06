require "rails_helper"

RSpec.describe EventAttendeeList do
  include_context "sample records"

  let(:report) { AttendanceReport.new(Event.where(id: event.id)) }

  before do
    event.attendances.create!(member: member)
    event.attendances.create!(member: other_member)
  end

  it "[A5T-4][Sunny day] sorts by classification, major, and role with a stable name fallback" do
    other_member.update!(role: Role.find_or_create_by!(name: "president"))
    expect(described_class.new(report, sort: "classification").members).to eq([ member, other_member ])
    expect(described_class.new(report, sort: "major").members).to eq([ member, other_member ])
    expect(described_class.new(report, sort: "role").members).to eq([ member, other_member ])
    expect(described_class.new(report).roles).to eq(%w[member president])
  end

  it "[A5T-4][Sunny day] finds missing or whitespace-only demographics using the same labels as the charts" do
    member.update!(classification: "\t\n", major: "\r ")
    list = described_class.new(report, classification: "Not provided", major: "Not provided")
    expect(list.members).to eq([ member ])
    expect(report.breakdown(:classification).last[:label]).to eq("Not provided")
  end

  it "[A5T-4][Sunny day] finds Google-only names and email without including people from other events" do
    member.update!(first_name: nil, last_name: nil, google_name: "Avery Example")
    outsider = Member.create!(email: "avery@example.com", role: member_role)
    other_event.attendances.create!(member: outsider)
    expect(described_class.new(report, attendee_search: "AVERY").members).to eq([ member ])
    expect(described_class.new(report, attendee_search: "alex.morgan@example").members).to eq([ member ])
  end

  it "[A5T-4][Sunny day] does not filter officer totals when searching the attendee list" do
    member.update!(role: Role.find_or_create_by!(name: "officer"))
    list = described_class.new(report, role: "member")
    expect(list.members).to eq([ other_member ])
    expect(list.officers).to eq([ member ])
  end
end
