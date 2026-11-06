require "rails_helper"

RSpec.describe "Stored role authorization", type: :request do
  include_context "sample records"

  it "[A5T-4][Rainy day] keeps home and event pages public without exposing attendance or officer controls" do
    event.attendances.create!(member: member)
    [ root_path, events_path, event_path(event) ].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign in with Google")
      expect(response.body).not_to include(member.email, "attendance-heading", "Switch role", "Edit event")
    end
  end

  it "removes the public demo selector" do
    get "/role"
    expect(response).to have_http_status(:not_found)
    post "/role", params: { role: "officer" }
    expect(response).to have_http_status(:not_found)
    get members_path
    expect(response).to redirect_to(root_path)
  end

  it "[A5T-26][Rainy day] requires login before accepting a check-in" do
    expect do
      post event_attendances_path(event), params: { email: member.email }
    end.not_to change(Attendance, :count)
    expect(response).to redirect_to(root_path)
  end

  it "uses the stored role on every request, including revocation" do
    officer = sign_in_as("officer")
    get members_path
    expect(response).to have_http_status(:ok)

    officer.update!(role: member_role)
    get members_path
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("You are not authorized to access that page.")
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "protects every officer action from #{role || 'anonymous'} direct requests" do
      person = sign_in_as(role) if role
      attendance = member.attendances.create!(event: event)
      type = event.event_type
      original_counts = [ Member.count, Event.count, EventType.count, Attendance.count ]
      original_event = event.attributes
      original_member = member.attributes

      [ members_path, member_path(member), new_member_path, new_event_path, edit_event_path(event),
        event_types_path, new_event_type_path, edit_event_type_path(type) ].each do |path|
        get path, params: { role: "officer" }
        expect(response).to redirect_to(root_path)
      end
      post events_path, params: { event: { name: "Unauthorized" }, role: "officer" }
      expect(response).to redirect_to(root_path)
      patch event_path(event), params: { event: { name: "Unauthorized" } }
      expect(response).to redirect_to(root_path)
      post event_manual_attendances_path(event), params: { email: "other@example.com" }
      expect(response).to redirect_to(root_path)
      delete event_attendance_path(event, attendance)
      expect(response).to redirect_to(root_path)
      if person
        %w[member officer president].each do |target_role|
          target = Role.find_or_create_by!(name: target_role)
          patch update_role_member_path(person), params: { member: { role_id: target.id } }
          expect(response).to redirect_to(root_path)
          expect(person.reload.role.name).to eq(role)
        end
      end
      expect([ Member.count, Event.count, EventType.count, Attendance.count ]).to eq(original_counts)
      expect(event.reload.attributes).to eq(original_event)
      expect(member.reload.attributes).to eq(original_member)
    end
  end

  it "gives the existing President role officer permissions" do
    sign_in_as("president")
    get members_path
    expect(response).to have_http_status(:ok)
    get new_event_path
    expect(response).to have_http_status(:ok)
  end

  it "does not let an officer change their own role" do
    person = sign_in_as("officer")
    president = Role.find_or_create_by!(name: "president")
    expect do
      patch update_role_member_path(person), params: { member: { role_id: president.id } }
    end.not_to change { person.reload.role_id }
    follow_redirect!
    expect(response.body).to include("You cannot change your own role.")
    expect(response.body).not_to include("Save role")
  end

  context "as a Member" do
    before { sign_in_as("member") }

    it "can view home, events, and event details" do
      [ root_path, events_path, event_path(event) ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
      end
    end

    it "cannot access the member directory or an individual member by URL" do
      [ members_path, member_path(member) ].each do |path|
        get path
        expect(response).to redirect_to(root_path)
        follow_redirect!
        expect(response.body).to include("You are not authorized to access that page.")
        expect(response.body).not_to include(member.email)
      end
    end

    it "cannot directly access event creation or editing pages" do
      [ new_event_path, edit_event_path(event) ].each do |path|
        get path
        expect(response).to redirect_to(root_path)
      end
    end

    it "cannot create an event with a direct POST" do
      type = EventType.from_name("Meeting").tap(&:save!)
      expect do
        post events_path, params: { event: { name: "Unauthorized event", date: "2026-09-20", event_type_id: type.id, location: "Campus" } }
      end.not_to change(Event, :count)
      expect(response).to redirect_to(root_path)
    end

    it "does not expose event-type management links" do
      get events_path

      expect(response.body).not_to include("Manage event types")
    end

    it "cannot update an event with a direct PATCH" do
      expect do
        patch event_path(event), params: { event: { name: "Unauthorized edit" } }
      end.not_to change { event.reload.name }
      expect(response).to redirect_to(root_path)
    end

    %w[open rescheduled canceled finished].each do |status|
      it "cannot change an event status to #{status} with a direct PATCH" do
        event.update!(status: status == "open" ? "canceled" : "open")

        expect do
          patch event_path(event), params: { event: { status: status } }
        end.not_to change { event.reload.status }

        expect(response).to redirect_to(root_path)
      end
    end

    it "cannot remove attendance with a direct DELETE" do
      attendance = event.attendances.create!(member: member)
      expect do
        delete event_attendance_path(event, attendance)
      end.not_to change(Attendance, :count)
      expect(response).to redirect_to(root_path)
    end

    it "[A5T-4][Rainy day] does not reveal attendee information on event details" do
      event.attendances.create!(member: member)
      get event_path(event)

      expect(response.body).not_to include(member.email, member.full_name, "attendance-heading")
    end
  end

  context "as an Officer" do
    before { sign_in_as("officer") }

    it "can access the member directory and individual member details" do
      [ members_path, member_path(member) ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(member.full_name, member.email)
      end
    end

    it "can access event creation and editing pages" do
      [ new_event_path, edit_event_path(event) ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('name="event[name]"')
      end
    end

    it "[A5T-4][Sunny day] can see who attended an event and when they checked in" do
      event.attendances.create!(member: member)
      get event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(member.full_name, member.email, "Checked in (UTC)")
    end
  end
end
