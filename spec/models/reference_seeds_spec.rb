require "rails_helper"

RSpec.describe "Reference and demo seeds", type: :model do
  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("SEED_DEMO_DATA").and_return(nil)
    allow($stdout).to receive(:puts)
  end

  it "populates reference data outside development without creating demo people or events" do
    expect { Rails.application.load_seed }
      .to change(Member, :count).by(0).and change(Event, :count).by(0).and change(Attendance, :count).by(0)

    expect(Role.pluck(:name)).to include("student", "member", "officer", "president")
    expect(EventType.pluck(:name)).to include("Meeting", "Professional Development", "Service")
    expect { Rails.application.load_seed }.to change(Role, :count).by(0).and change(EventType, :count).by(0)
  end

  it "can rerun demo seeds without duplicating records or overwriting roles and event details" do
    allow(ENV).to receive(:[]).with("SEED_DEMO_DATA").and_return("true")
    Rails.application.load_seed
    member = Member.find_by!(email: "alex.morgan@example.com")
    member.update!(role: Role.find_by!(name: "president"))
    event = Event.find_by!(name: "Fall Welcome Meeting")
    event.update!(description: "Edited description", event_type: EventType.from_name("Custom category"))
    counts = [ Role.count, EventType.count, Member.count, Event.count, Attendance.count ]

    Rails.application.load_seed

    expect([ Role.count, EventType.count, Member.count, Event.count, Attendance.count ]).to eq(counts)
    expect(member.reload.role.name).to eq("president")
    expect(event.reload.description).to eq("Edited description")
    expect(event.event_type.name).to eq("Custom category")
  end
end
