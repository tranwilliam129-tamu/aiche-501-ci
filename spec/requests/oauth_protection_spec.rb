require "rails_helper"

RSpec.describe "OAuth request and session protection", type: :request do
  around do |example|
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    OmniAuth.config.test_mode = false
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  def start_oauth(params = {})
    get root_path
    token = response.parsed_body.at_css('meta[name="csrf-token"]')["content"]
    post google_sign_in_path, params: params.merge(authenticity_token: token)
    URI.decode_www_form(URI(response.location).query.to_s).to_h
  end

  it "[A5T-15][Rainy day] rejects GET and missing/invalid CSRF tokens on the authorization request" do
    get google_sign_in_path
    expect(response).to have_http_status(:not_found)
    [ nil, "invalid" ].each do |token|
      post google_sign_in_path, params: { authenticity_token: token }
      expect(response.location).to start_with("/auth/failure")
      follow_redirect!
      expect(response).to redirect_to(root_path)
    end
  end

  %w[aiche-501-dev.herokuapp.com aiche-501-prod.herokuapp.com].each do |hostname|
    it "[A5T-15][Sunny day] uses the current HTTPS host for the #{hostname} callback and prevents option overrides" do
      host! hostname
      https!
      query = start_oauth(scope: "https://www.googleapis.com/auth/drive", state: "chosen-by-user",
        redirect_uri: "https://example.org/callback", access_type: "offline")

      expect(URI(response.location).host).to eq("accounts.google.com")
      expect(query["redirect_uri"]).to eq("https://#{hostname}/auth/google_oauth2/callback")
      expect(query["client_id"]).to eq("test-google-client-id")
      expect(query["scope"].split).to match_array(%w[openid email profile])
      expect(query["state"]).to be_present
      expect(query["state"]).not_to eq("chosen-by-user")
      expect(query["access_type"]).to eq("online")
      expect(query["code_challenge_method"]).to eq("S256")
      expect(query["code_challenge"]).to be_present
    end
  end

  it "[A5T-15][Rainy day] rejects missing or mismatched OAuth state before any Google token exchange" do
    [ nil, "incorrect" ].each do |state|
      start_oauth
      get google_callback_path, params: { code: "unused-code", state: state }
      expect(response.location).to eq("/auth/failure")
      follow_redirect!
      expect(response).to redirect_to(root_path)
    end
  end

  it "[A5T-15][Sunny day] exchanges a mocked code with PKCE, rotates the session, and never stores Google tokens" do
    Role.find_or_create_by!(name: "student")
    query = start_oauth
    get root_path
    previous_session = request.session.id.to_s
    token_request = stub_request(:post, "https://oauth2.googleapis.com/token").with do |req|
      body = URI.decode_www_form(req.body).to_h
      challenge = Base64.urlsafe_encode64(Digest::SHA256.digest(body.fetch("code_verifier")), padding: false)
      body["code"] == "mock-code" && body["redirect_uri"].end_with?(google_callback_path) && challenge == query["code_challenge"]
    end.to_return(status: 200, headers: { "Content-Type" => "application/json" },
      body: { access_token: "mock-access-token", token_type: "Bearer", expires_in: 3600 }.to_json)
    stub_request(:get, "https://www.googleapis.com/oauth2/v3/userinfo")
      .to_return(headers: { "Content-Type" => "application/json" }, body: google_auth.extra.raw_info.to_json)
    stub_request(:post, "https://www.googleapis.com/oauth2/v3/tokeninfo")
      .to_return(headers: { "Content-Type" => "application/json" }, body: { scope: "openid email profile" }.to_json)

    get google_callback_path, params: { code: "mock-code", state: query["state"] }

    expect(token_request).to have_been_requested.once
    expect(response).to redirect_to(root_path)
    expect(request.session.id.to_s).not_to eq(previous_session)
    expect(request.session[:member_id]).to eq(Member.find_by!(google_uid: "google-123").id)
    expect(request.session.to_h.keys).to contain_exactly("session_id", "member_id", "flash")
    expect(response.headers["set-cookie"].to_s).to include("httponly", "samesite=lax")

    # OAuth state is single-use, even with the same authorization code.
    get google_callback_path, params: { code: "mock-code", state: query["state"] }
    expect(response.location).to eq("/auth/failure")
    expect(token_request).to have_been_requested.once
  end

  it "[A5T-15][Rainy day] requires a Rails CSRF token to sign out" do
    # Mock only the provider, leaving Rails CSRF protections enabled.
    OmniAuth.config.test_mode = true
    Role.find_or_create_by!(name: "student")
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth
    start_oauth
    follow_redirect!
    delete sign_out_path
    expect(response).to have_http_status(:unprocessable_content)
    get root_path
    expect(response.body).to include("Signed in as")
    token = response.parsed_body.at_css('meta[name="csrf-token"]')["content"]
    delete sign_out_path, params: { authenticity_token: token }
    follow_redirect!
    expect(response.body).not_to include("Signed in as")
  end
end
