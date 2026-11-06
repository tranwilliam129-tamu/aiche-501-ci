RSpec.shared_context "sample records" do
  let!(:member_role) { Role.find_or_create_by!(name: "member") }

  let(:member) do
    Member.create!(first_name: "Alex", last_name: "Morgan", email: "alex.morgan@example.com",
      major: "Chemical Engineering", classification: "Junior", role: member_role)
  end

  let(:other_member) do
    Member.create!(first_name: "Priya", last_name: "Patel", email: "priya.patel@example.com",
      major: "Chemistry", classification: "Senior", role: member_role)
  end

  let(:event) do
    Event.create!(name: "Chapter Meeting", date: Date.current, event_type: EventType.from_name("Meeting"),
      location: "Engineering Building", description: "Meet your chapter.")
  end

  let(:other_event) do
    Event.create!(name: "Career Workshop", date: Date.current + 7, event_type: EventType.from_name("Professional Development"),
      location: "Student Center", description: "Prepare for your next internship.")
  end

  def set_event_code(record = event, code = "MEETING1")
    record.update!(check_in_code: code)
    record.check_in_code
  end
end
