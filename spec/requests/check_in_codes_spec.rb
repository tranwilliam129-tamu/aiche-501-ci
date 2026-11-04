require "rails_helper"

RSpec.describe "Event check-in codes", type: :request do
  include_context "sample records"
  include ActiveSupport::Testing::TimeHelpers

  %w[officer president].each do |role|
    it "[A5T-25][Sunny day] lets a #{role} save, view, and replace a chosen code without changing attendance" do
      sign_in_as(role)
      attendance = event.attendances.create!(member: member)
      set_event_code(other_event, "CAREER26")
      other_code = other_event.check_in_code

      get event_path(event)
      expect(response.body).to include("Save check-in code")
      expect(response.parsed_body.at_css('input#event_check_in_code')["value"]).to be_nil
      expect(response.parsed_body.at_css("form[action='#{event_attendances_path(event)}']")).to be_nil
      patch event_check_in_code_path(event), params: { check_in_code: "  Microsoft-2026  " }
      expect(response).to redirect_to(event_path(event))
      code = event.reload.check_in_code
      expect(code).to eq("MICROSOFT-2026")
      follow_redirect!
      expect(response.parsed_body.at_css(".check-in-code").text).to eq(code)
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.parsed_body.at_css('meta[name="turbo-cache-control"]')["content"]).to eq("no-cache")
      expect(response.parsed_body.at_css('input#check_in_code')["value"]).to be_nil
      expect(response.parsed_body.at_css('input#event_check_in_code')["value"]).to eq(code)
      expect(response.body).not_to include("Check-in is not available yet")
      get event_path(event)
      expect(response.parsed_body.at_css(".check-in-code").text).to eq(code)

      patch event_check_in_code_path(event), params: { check_in_code: code }
      expect(event.reload.check_in_code).to eq(code)
      patch event_check_in_code_path(event), params: { check_in_code: "Workshop27" }
      expect(event.reload.check_in_code).to eq("WORKSHOP27")
      expect(other_event.reload.check_in_code).to eq(other_code)
      expect(event.attendances).to contain_exactly(attendance)
    end
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-25][Rainy day] prevents #{role || 'visitors'} from viewing or managing codes, even with a forged role" do
      sign_in_as(role) if role
      code = set_event_code
      [ root_path, events_path, event_path(event) ].each do |path|
        get path, params: { role: "president" }
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(code, "Save check-in code", "check-in-code-heading", "event_check_in_code")
      end

      post event_check_in_code_path(other_event), params: { role: "officer", check_in_code: "FORGED12" }
      expect(response).to redirect_to(root_path)
      expect(other_event.reload.check_in_code).to be_nil
      patch event_check_in_code_path(event), params: { role: "president", check_in_code: "FORGED12" }
      expect(response).to redirect_to(root_path)
      expect(event.reload.check_in_code).to eq(code)
    end
  end

  it "[A5T-25][Rainy day] checks the stored role again after officer access is revoked" do
    officer = sign_in_as("officer")
    code = set_event_code
    get event_path(event)
    expect(response.body).to include(code)

    officer.update!(role: member_role)
    get event_path(event)
    expect(response.body).not_to include(code, "check-in-code-heading")
    patch event_check_in_code_path(event), params: { check_in_code: "FORGED12" }
    expect(response).to redirect_to(root_path)
    expect(event.reload.check_in_code).to eq(code)
  end

  it "[A5T-25][Rainy day] keeps code updates separate from event details and ignores forged fields when saving a code" do
    sign_in_as("officer")
    patch event_path(event), params: { event: { name: "Updated meeting", check_in_code: "FORGED12" } }
    expect(event.reload.check_in_code).to be_nil
    expect(event.name).to eq("Updated meeting")

    post events_path, params: { event: event.attributes.slice("name", "date", "event_type_id", "location").merge(check_in_code: "FORGED12") }
    expect(Event.order(:id).last.check_in_code).to be_nil
    post event_check_in_code_path(event), params: { check_in_code: "SAVED123", name: "Forged name", event_id: other_event.id }
    expect(event.reload.check_in_code).to eq("SAVED123")
    expect(event.name).to eq("Updated meeting")
    expect(other_event.reload.check_in_code).to be_nil
  end

  [ nil, "", "   ", "abc", "A" * 33, "bad code", "bad!", [ "CODE1234" ], { value: "CODE1234" } ].each do |code|
    it "[A5T-25][Rainy day] rejects invalid officer input #{code.inspect.truncate(40)} without a false success message or changing the saved code" do
      sign_in_as("officer")
      saved_code = set_event_code
      [ event, other_event ].each do |record|
        original_code = record.check_in_code
        patch event_check_in_code_path(record), params: { check_in_code: code }
        expect(record.reload.check_in_code).to eq(original_code)
        expect(response).to redirect_to(event_path(record))
        follow_redirect!
        expect(response.parsed_body.at_css(".flash-alert")).to be_present
        expect(response.body).not_to include("Check-in code saved")
      end
      expect(event.reload.check_in_code).to eq(saved_code)
    end
  end

  it "[A5T-25][Rainy day] rejects a code used by another event without losing the current code" do
    sign_in_as("officer")
    original_code = set_event_code
    set_event_code(other_event, "WORKSHOP2026")
    patch event_check_in_code_path(event), params: { check_in_code: " workshop2026 " }
    expect(event.reload.check_in_code).to eq(original_code)
    follow_redirect!
    expect(response.body).to include("already used by another event")
    expect(response.body).not_to include("Check-in code saved")
  end

  it "[A5T-25][Rainy day] uses the normal CSRF protection when saving a code" do
    sign_in_as("officer")
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    expect do
      patch event_check_in_code_path(event), params: { check_in_code: "WORKSHOP2026" }
    end.not_to change { event.reload.check_in_code }
    expect(response).to have_http_status(:unprocessable_content)

    get event_path(event)
    token = response.parsed_body.at_css('meta[name="csrf-token"]')["content"]
    patch event_check_in_code_path(event), params: { check_in_code: "WORKSHOP2026", authenticity_token: token }
    expect(response).to redirect_to(event_path(event))
    expect(event.reload.check_in_code).to eq("WORKSHOP2026")
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  it "[A5T-26][Rainy day] requires login even when the submitted code is correct" do
    code = set_event_code
    expect do
      post event_attendances_path(event), params: { check_in_code: code }
    end.not_to change(Attendance, :count)
    expect(response).to redirect_to(root_path)
  end

  context "when checking in" do
    before { sign_in(member) }

    it "[A5T-26][Rainy day] limits attempts per account with Solid Cache and allows another attempt after one minute" do
      cache = ActiveSupport::Cache.lookup_store(:solid_cache_store, namespace: "check-in-spec-#{SecureRandom.uuid}")
      allow(AttendancesController.cache_store).to receive(:increment) do |*args, **options|
        cache.increment(*args, **options)
      end
      code = set_event_code
      10.times { post event_attendances_path(event), params: { check_in_code: "WRONG123" } }
      expect do
        post event_attendances_path(event), params: { check_in_code: code }
      end.not_to change(Attendance, :count)
      follow_redirect!
      expect(response.body).to include("Too many check-in attempts")

      sign_in(other_member)
      expect do
        post event_attendances_path(event), params: { check_in_code: code }
      end.to change(Attendance, :count).by(1)

      sign_in(member)
      travel 61.seconds do
        expect do
          post event_attendances_path(event), params: { check_in_code: code }
        end.to change { event.attendances.where(member: member).count }.by(1)
      end
    end

    it "[A5T-26][Rainy day] blocks self check-in until the event has a code, while preserving manual corrections" do
      get event_path(event)
      expect(response.body).to include("Check-in is not available yet")
      expect(response.parsed_body.at_css("form[action='#{event_attendances_path(event)}']")).to be_nil
      expect do
        post event_attendances_path(event), params: { check_in_code: "ANYTHING" }
      end.not_to change(Attendance, :count)
      follow_redirect!
      expect(response.body).to include("Ask an officer to set a code")

      sign_in_as("officer")
      expect do
        post event_manual_attendances_path(event), params: { email: member.email }
      end.to change(Attendance, :count).by(1)
      expect do
        post event_manual_attendances_path(event), params: { email: member.email }
      end.not_to change(Attendance, :count)
      follow_redirect!
      expect(response.body).to include("already checked in")
    end

    [ nil, "", "   ", "WRONG123", "A" * 1000, [ "CODE1234" ], { value: "CODE1234" } ].each do |code|
      it "[A5T-26][Rainy day] rejects #{code.nil? ? 'missing' : code.class == String && code.length > 32 ? 'oversized' : code.inspect} code input" do
        set_event_code
        expect do
          post event_attendances_path(event), params: { check_in_code: code }
        end.not_to change(Attendance, :count)
        expect(response).to redirect_to(event_path(event))
        follow_redirect!
        expect(response.body).to include("Enter the correct check-in code for this event")
        expect(response.body).not_to include(event.check_in_code)
      end
    end

    it "[A5T-26][Sunny day] accepts lowercase and surrounding whitespace, then shows attendance instead of the form" do
      event.update!(check_in_code: "ABCD2345")
      expect do
        post event_attendances_path(event), params: { check_in_code: "  abcd2345 \n" }
      end.to change { event.attendances.where(member: member).count }.by(1)
      follow_redirect!
      expect(response.body).to include("Check-in successful", "You are already checked in")
      expect(response.parsed_body.at_css("form[action='#{event_attendances_path(event)}']")).to be_nil
    end

    it "[A5T-26][Rainy day] rejects another event's code even if the event ID is forged in the request body" do
      set_event_code
      code = set_event_code(other_event, "WORKSHOP26")
      expect do
        post event_attendances_path(event), params: { check_in_code: code, event_id: other_event.id }
      end.not_to change(Attendance, :count)
      expect(response).to redirect_to(event_path(event))
    end

    it "[A5T-26][Rainy day] rejects replaced codes and accepts the replacement without permitting another attendance" do
      old_code = set_event_code
      new_code = set_event_code(event, "WORKSHOP26")
      expect do
        post event_attendances_path(event), params: { check_in_code: old_code }
      end.not_to change(Attendance, :count)
      expect do
        post event_attendances_path(event), params: { check_in_code: new_code }
      end.to change(Attendance, :count).by(1)

      latest_code = set_event_code(event, "LATESTCODE")
      expect do
        post event_attendances_path(event), params: { check_in_code: latest_code }
      end.not_to change(Attendance, :count)
      follow_redirect!
      expect(response.body).to include("already checked in")
    end

    %w[student officer president].each do |role|
      it "[A5T-26][Rainy day] requires the correct code for a #{role}'s own check-in" do
        person = sign_in_as(role)
        code = set_event_code
        expect do
          post event_attendances_path(event)
        end.not_to change(Attendance, :count)
        expect do
          post event_attendances_path(event), params: { check_in_code: code }
        end.to change { event.attendances.where(member: person).count }.by(1)
      end
    end

    it "[A5T-26][Sunny day] allows different attendees to reuse the code and allows check-in after an officer removes attendance" do
      code = set_event_code
      post event_attendances_path(event), params: { check_in_code: code }
      sign_in(other_member)
      post event_attendances_path(event), params: { check_in_code: code }
      expect(event.attendances.count).to eq(2)
      sign_in_as("officer")
      delete event_attendance_path(event, event.attendances.find_by!(member: member))
      sign_in(member)
      expect do
        post event_attendances_path(event), params: { check_in_code: code }
      end.to change { event.attendances.where(member: member).count }.from(0).to(1)
    end
  end
end
