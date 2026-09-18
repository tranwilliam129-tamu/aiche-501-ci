RSpec.shared_context "sample records" do
  let(:member) do
    Member.create!(first_name: "Alex", last_name: "Morgan", email: "alex.morgan@example.com",
      major: "Chemical Engineering", classification: "Junior")
  end

  let(:other_member) do
    Member.create!(first_name: "Priya", last_name: "Patel", email: "priya.patel@example.com",
      major: "Chemistry", classification: "Senior")
  end

  let(:event) do
    Event.create!(name: "Chapter Meeting", date: Date.current, event_type: "Meeting",
      location: "Engineering Building", description: "Meet your chapter.")
  end

  let(:other_event) do
    Event.create!(name: "Career Workshop", date: Date.current + 7, event_type: "Professional Development",
      location: "Student Center", description: "Prepare for your next internship.")
  end
end
