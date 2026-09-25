require "rails_helper"

RSpec.describe "Attendance check-in", type: :request do
  include_context "sample records"

  before { post role_path, params: { role: "member" } }

  it "checks in an existing member and records a timestamp" do
    expect do
      post event_attendances_path(event), params: { email: "  #{member.email.upcase}  " }
    end.to change(Attendance, :count).by(1)

    attendance = event.attendances.find_by!(member: member)
    expect(attendance.created_at).to be_present
    expect(response).to redirect_to(event_path(event))
    follow_redirect!
    expect(response.body).to include("Check-in successful.")
  end

  it "does not create duplicate attendance" do
    event.attendances.create!(member: member)
    expect do
      post event_attendances_path(event), params: { email: member.email }
    end.not_to change(Attendance, :count)

    follow_redirect!
    expect(response.body).to include("already checked in")
  end

  it "rejects an unknown email" do
    expect do
      post event_attendances_path(event), params: { email: "unknown@example.com" }
    end.not_to change(Attendance, :count)

    follow_redirect!
    expect(response.body).to include("No member was found")
  end

  it "rejects blank or missing input" do
    [ "  ", nil ].each do |email|
      expect do
        post event_attendances_path(event), params: { email: email }
      end.not_to change(Attendance, :count)

      follow_redirect!
      expect(response.body).to include("Enter your email address.")
    end
  end

  it "lets officers add and remove attendance" do
    post role_path, params: { role: "officer" }
    expect do
      post event_attendances_path(event), params: { email: member.email }
    end.to change(Attendance, :count).by(1)

    attendance = event.attendances.find_by!(member: member)
    expect do
      delete event_attendance_path(event, attendance)
    end.to change(Attendance, :count).by(-1)

    follow_redirect!
    expect(response.body).to include("Attendance removed.")
  end

  it "does not remove attendance belonging to a different event" do
    post role_path, params: { role: "officer" }
    attendance = other_event.attendances.create!(member: member)

    expect do
      delete event_attendance_path(event, attendance)
    end.not_to change(Attendance, :count)
    expect(response).to have_http_status(:not_found)
  end
end
