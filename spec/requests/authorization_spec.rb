require "rails_helper"

RSpec.describe "Demo role authorization", type: :request do
  include_context "sample records"

  it "asks a first-time visitor to choose a role" do
    get root_path
    expect(response).to redirect_to(role_path)
    follow_redirect!
    expect(response.body).to include("Continue as Member", "Continue as Officer")
  end

  it "rejects unknown or missing roles" do
    [ "admin", nil ].each do |role|
      post role_path, params: { role: role }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Please choose Member or Officer.")
    end

    get members_path
    expect(response).to redirect_to(role_path)
  end

  it "requires a role before accepting a check-in" do
    expect do
      post event_attendances_path(event), params: { email: member.email }
    end.not_to change(Attendance, :count)
    expect(response).to redirect_to(role_path)
  end

  it "stores the role across requests and revokes officer access when switched" do
    post role_path, params: { role: "officer" }
    get members_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Demo role: Officer")

    post role_path, params: { role: "member" }
    get members_path
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("Demo role: Member", "You are not authorized to access that page.")
  end

  context "as a Member" do
    before { post role_path, params: { role: "member" } }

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

    it "keeps saved member roles separate from demo session access" do
      member.update!(role: Role.find_or_create_by!(name: "president"))
      get member_path(member)

      expect(response).to redirect_to(root_path)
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

    it "does not reveal attendee information on event details" do
      event.attendances.create!(member: member)
      get event_path(event)

      expect(response.body).not_to include(member.email, member.full_name, "attendance-heading")
    end
  end

  context "as an Officer" do
    before { post role_path, params: { role: "officer" } }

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

    it "can see who attended an event and when they checked in" do
      event.attendances.create!(member: member)
      get event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(member.full_name, member.email, "Checked in (UTC)")
    end
  end
end
