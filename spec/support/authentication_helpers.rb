module AuthenticationHelpers
  def google_auth(uid: "google-123", email: "new.user@gmail.com", verified: true, hd: nil,
    name: "New User", first_name: "New", last_name: "User")
    OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: uid,
      info: { email: email, name: name, first_name: first_name, last_name: last_name },
      extra: { raw_info: { sub: uid, email: email, email_verified: verified,
        hd: hd, name: name, given_name: first_name, family_name: last_name } }
    )
  end

  def sign_in(person)
    person.update!(google_uid: "google-member-#{person.id}") unless person.google_uid
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth(uid: person.google_uid, email: person.email)
    post google_sign_in_path
    follow_redirect!
    destination = person.profile_completion_required? ? edit_profile_path : root_path
    expect(response).to redirect_to(destination)
    person
  end

  def sign_in_as(role)
    person = Member.find_or_create_by!(email: "signed-in-#{role}@gmail.com") do |record|
      record.first_name = "Signed"
      record.last_name = "In"
      record.role = Role.find_or_create_by!(name: role)
    end
    sign_in(person)
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers
  config.around(:each, type: :request) do |example|
    original_mode = OmniAuth.config.test_mode
    original_mocks = OmniAuth.config.mock_auth.dup
    OmniAuth.config.test_mode = true
    # Missing mocks fail closed instead of accepting OmniAuth's default user.
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials
    example.run
  ensure
    OmniAuth.config.test_mode = original_mode
    OmniAuth.config.mock_auth = original_mocks
  end
end
