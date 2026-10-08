Rails.application.config.x.google_login_enabled =
  ENV["GOOGLE_CLIENT_ID"].present? && ENV["GOOGLE_CLIENT_SECRET"].present?

OmniAuth.config.allowed_request_methods = [ :post ]
OmniAuth.config.logger = Rails.logger
# Use the same friendly failure route in development, test, and production.
OmniAuth.config.on_failure = ->(_env) { [ 302, { "location" => "/auth/failure" }, [] ] }

if Rails.application.config.x.google_login_enabled
  Rails.application.config.middleware.use OmniAuth::Builder do
    provider :google_oauth2, ENV.fetch("GOOGLE_CLIENT_ID"), ENV.fetch("GOOGLE_CLIENT_SECRET"),
      scope: "openid,email,profile", access_type: "online", prompt: "select_account",
      pkce: true, overridable_authorize_options: []
    # The strategy derives the callback from the current request's host and HTTPS
    # scheme. Do not set a shared redirect_uri/full_host for the two Heroku apps.
  end
end
