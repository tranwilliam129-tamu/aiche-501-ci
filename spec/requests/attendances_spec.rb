require "rails_helper"

RSpec.describe "Attendance check-in", type: :request do
  include_context "sample records"

  before do
    sign_in(member)
    set_event_code
  end

  it "[A5T-26][Rainy day] checks in the signed-in member and ignores forged email and member IDs" do
    other_member
    expect do
      post event_attendances_path(event), params: { check_in_code: event.check_in_code, email: other_member.email, member_id: other_member.id }
    end.to change(Attendance, :count).by(1)

    attendance = event.attendances.find_by!(member: member)
    expect(attendance.created_at).to be_present
    expect(response).to redirect_to(event_path(event))
    follow_redirect!
    expect(response.body).to include("Check-in successful.")
  end

  %w[open rescheduled canceled finished].each do |status|
    [ 0, -1 ].each do |days_from_today|
      it "[A5T-26][Sunny day] still allows check-in for a #{status} event #{days_from_today.zero? ? 'today' : 'in the past'}" do
        event.update!(status: status, date: Date.current + days_from_today)

        get event_path(event)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css("form[action='#{event_attendances_path(event)}'] input[type='submit'][value='Check in']:not([disabled])")).to be_present

        expect do
          post event_attendances_path(event), params: { check_in_code: event.check_in_code, email: member.email }
        end.to change { event.attendances.where(member: member).count }.by(1)

        expect(response).to redirect_to(event_path(event))
        follow_redirect!
        expect(response.body).to include("Check-in successful.")
        expect(event.reload.status).to eq(status)
      end
    end
  end

  it "[A5T-26][Rainy day] does not create duplicate attendance" do
    event.attendances.create!(member: member)
    expect do
      post event_attendances_path(event), params: { check_in_code: event.check_in_code, email: member.email }
    end.not_to change(Attendance, :count)

    follow_redirect!
    expect(response.body).to include("already checked in")
  end

  it "rejects an unknown email" do
    sign_in_as("officer")
    expect do
      post event_manual_attendances_path(event), params: { email: "unknown@example.com" }
    end.not_to change(Attendance, :count)

    follow_redirect!
    expect(response.body).to include("No member was found")
  end

  it "rejects blank or missing input" do
    sign_in_as("officer")
    [ "  ", nil ].each do |email|
      expect do
        post event_manual_attendances_path(event), params: { email: email }
      end.not_to change(Attendance, :count)

      follow_redirect!
      expect(response.body).to include("Enter the member&#39;s email address.")
    end
  end

  it "lets officers add and remove attendance" do
    sign_in_as("officer")
    expect do
      post event_manual_attendances_path(event), params: { email: "  #{member.email.upcase}  " }
    end.to change(Attendance, :count).by(1)

    attendance = event.attendances.find_by!(member: member)
    expect do
      delete event_attendance_path(event, attendance)
    end.to change(Attendance, :count).by(-1)

    follow_redirect!
    expect(response.body).to include("Attendance removed.")
  end

  it "does not remove attendance belonging to a different event" do
    sign_in_as("officer")
    attendance = other_event.attendances.create!(member: member)

    expect do
      delete event_attendance_path(event, attendance)
    end.not_to change(Attendance, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "requires officer access for manual attendance" do
    expect do
      post event_manual_attendances_path(event), params: { email: other_member.email }
    end.not_to change(Attendance, :count)
    expect(response).to redirect_to(root_path)
  end
end
