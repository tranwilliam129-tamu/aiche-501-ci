require "rails_helper"

RSpec.describe "Google sessions", type: :request do
  include_context "sample records"

  before { Role.find_or_create_by!(name: "student") }

  def authenticate(auth)
    OmniAuth.config.mock_auth[:google_oauth2] = auth
    post google_sign_in_path
    follow_redirect!
  end

  it "[A5T-15][Sunny day] creates a Student session from Google without trusting submitted roles or profile data" do
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth(email: "  NEW.USER@gmail.com ")
    expect do
      post google_sign_in_path, params: { role: "officer", role_id: member_role.id, major: "Forged" }
      follow_redirect!
    end.to change(Member, :count).by(1)

    person = Member.find_by!(google_uid: "google-123")
    expect(person).to have_attributes(email: "new.user@gmail.com", first_name: "New", last_name: "User",
      google_name: "New User", major: nil, classification: nil)
    expect(person.role.name).to eq("student")
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("Signed in as New User", "Student", "Sign out")
    get members_path
    expect(response).to redirect_to(root_path)
    post event_attendances_path(event), params: { check_in_code: event.generate_check_in_code! }
    expect(event.attendances.find_by!(member: person)).to be_present
  end

  it "[A5T-15][Sunny day] identifies returning users by UID even if Google's email now matches another profile" do
    member.update!(google_uid: "returning-google-id")
    original = member.attributes
    other_member
    expect do
      authenticate(google_auth(uid: member.google_uid, email: other_member.email))
    end.not_to change(Member, :count)
    expect(member.reload.attributes).to eq(original)
    expect(other_member.reload.google_uid).to be_nil
    post event_attendances_path(event), params: { check_in_code: event.generate_check_in_code! }
    expect(event.attendances.sole.member).to eq(member)
  end

  [ [ "legacy@gmail.com", nil ], [ "legacy@university.edu", "university.edu" ] ].each do |email, hd|
    it "[A5T-15][Sunny day] safely links #{email} and preserves role, profile information, and attendance" do
      member.update!(email: email, role: Role.find_or_create_by!(name: "officer"))
      attendance = member.attendances.create!(event: event)
      original = member.attributes.except("google_uid", "google_name", "updated_at")

      expect do
        authenticate(google_auth(email: " #{email.upcase} ", hd: hd))
      end.not_to change(Member, :count)

      expect(member.reload.google_uid).to eq("google-123")
      expect(member.attributes.except("google_uid", "google_name", "updated_at")).to eq(original)
      expect(member.attendances).to contain_exactly(attendance)
      get members_path
      expect(response).to have_http_status(:ok)
    end
  end

  it "[A5T-15][Sunny day] links an email-only Member profile and fills only available names" do
    member.update!(email: "legacy@gmail.com", first_name: nil, last_name: nil, major: nil, classification: nil)
    authenticate(google_auth(email: member.email, first_name: nil, last_name: nil, name: "SingleName"))

    expect(member.reload).to have_attributes(google_uid: "google-123", google_name: "SingleName",
      first_name: nil, last_name: nil, major: nil, classification: nil, role: member_role)
    expect(member.full_name).to eq("SingleName")
    expect(response).to redirect_to(root_path)
  end

  it "sends an imported account to profile completion after Google sign-in" do
    imported = Member.create!(
      email: "imported@gmail.com", role: member_role, profile_completion_required: true
    )
    authenticate(google_auth(email: imported.email))

    expect(response).to redirect_to(edit_profile_path)
    expect(imported.reload).to have_attributes(
      first_name: "New", last_name: "User", profile_completion_required: true
    )
  end

  it "[A5T-15][Rainy day] does not link a third-party email even when Google marks it verified" do
    original = member.attributes
    expect { authenticate(google_auth(email: member.email)) }.not_to change(Member, :count)
    expect(member.reload.attributes).to eq(original)
    follow_redirect!
    expect(response.body).to include("could not be completed")
    expect(response.body).not_to include("Signed in as")
  end

  it "[A5T-15][Sunny day] allows a new verified third-party account only as Student" do
    authenticate(google_auth(email: "new@yahoo.com"))
    expect(Member.find_by!(google_uid: "google-123").role.name).to eq("student")
  end

  [ false, nil, "false", "true" ].each do |verified|
    it "[A5T-15][Rainy day] rejects an email whose verified claim is #{verified.inspect}" do
      member.update!(email: "legacy@gmail.com")
      expect { authenticate(google_auth(email: member.email, verified: verified)) }.not_to change(Member, :count)
      expect(member.reload.google_uid).to be_nil
      get members_path
      expect(response).to redirect_to(root_path)
    end
  end

  it "[A5T-15][Rainy day] rejects an email already linked to a different Google account" do
    member.update!(email: "legacy@gmail.com", google_uid: "existing-google-id")
    original = member.attributes
    expect { authenticate(google_auth(email: member.email)) }.not_to change(Member, :count)
    expect(member.reload.attributes).to eq(original)
    follow_redirect!
    expect(response.body).not_to include("Signed in as")
  end

  [ :access_denied, :invalid_credentials, :csrf_detected ].each do |error|
    it "[A5T-15][Rainy day] handles #{error} without signing in or displaying provider details" do
      expect do
        authenticate(error)
        follow_redirect!
        follow_redirect!
      end.not_to change(Member, :count)
      expect(response.body).to include("Google sign-in was canceled or could not be completed")
      expect(response.body).not_to include("Signed in as", error.to_s)
    end
  end

  it "[A5T-15][Rainy day] rejects forged callback parameters without an OmniAuth identity" do
    OmniAuth.config.test_mode = false
    member
    expect do
      get google_callback_path, params: { uid: "forged", email: member.email, role: "officer" }
      follow_redirect!
      follow_redirect!
    end.not_to change(Member, :count)
    expect(response.body).not_to include("Signed in as")
  end

  it "[A5T-15][Rainy day] does not render raw failure text or redirect to a supplied origin" do
    get authentication_failure_path, params: { message: "secret-provider-error", origin: "https://example.org" }
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).not_to include("secret-provider-error")
  end

  it "[A5T-15][Rainy day] does not let the public failure URL sign out an authenticated user" do
    sign_in_as("officer")
    get authentication_failure_path
    get members_path
    expect(response).to have_http_status(:ok)
  end

  it "[A5T-15][Sunny day] logs out and revokes access to user actions and officer pages" do
    sign_in_as("officer")
    delete sign_out_path
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("Signed out successfully.", "Sign in with Google")
    expect(response.body).not_to include("Signed in as")
    get members_path
    expect(response).to redirect_to(root_path)
    expect { post event_attendances_path(event) }.not_to change(Attendance, :count)
  end

  it "[A5T-15][Rainy day] does not allow GET logout" do
    sign_in_as("officer")
    get sign_out_path
    expect(response).to have_http_status(:not_found)
    get members_path
    expect(response).to have_http_status(:ok)
  end

  it "[A5T-15][Rainy day] treats a deleted account's session as signed out" do
    person = sign_in_as("officer")
    person.destroy!
    get members_path
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).not_to include("Signed in as")
  end

  it "[A5T-15][Rainy day] shows unavailable login without offering a bypass" do
    allow(Rails.application.config.x).to receive(:google_login_enabled).and_return(false)
    get root_path
    expect(response.body).to include("Google login is unavailable.")
    expect(response.parsed_body.at_css("form[action='#{google_sign_in_path}']")).to be_nil
    expect { authenticate(google_auth) }.not_to change(Member, :count)
    get members_path
    expect(response).to redirect_to(root_path)
  end
end
