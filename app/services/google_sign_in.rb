# Only call this with the server-side auth hash produced by OmniAuth, never params.
class GoogleSignIn
  Error = Class.new(StandardError)

  def self.call(auth)
    new(auth).call
  end

  def initialize(auth)
    @auth = auth || {}
    @uid = @auth["uid"]
    @claims = @auth.dig("extra", "raw_info") || {}
  end

  def call
    unless @auth["provider"] == "google_oauth2" && @uid.is_a?(String) && @uid.match?(/\A\S+\z/) && @claims["sub"] == @uid
      raise Error, "Missing Google identity"
    end

    attempts = 0
    begin
      Member.transaction(requires_new: true) do
        # Google IDs are stable; email addresses can change. Never switch a
        # returning user to a different profile because their email changed.
        returning_member = Member.find_by(google_uid: @uid)
        return returning_member if returning_member

        email = Member.normalize_value_for(:email, @claims["email"].to_s)
        unless @claims["sub"] == @uid && @claims["email_verified"] == true && email.match?(URI::MailTo::EMAIL_REGEXP)
          raise Error, "A verified Google email is required"
        end

        member = Member.lock.find_by(email: email)
        if member
          raise Error, "Google identity conflict" if member.google_uid.present? && member.google_uid != @uid
          raise Error, "Email ownership requires independent verification" unless authoritative_email?(email)
        else
          member = Member.new(email: email, role: Role.find_by!(name: "student"))
        end

        member.google_uid = @uid
        member.google_name ||= @claims["name"].presence
        member.first_name = @claims["given_name"].presence if member.first_name.blank?
        member.last_name = @claims["family_name"].presence if member.last_name.blank?
        member.save!
        member
      end
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      # A simultaneous first login/import may have won either unique index.
      # Retry after rolling back the savepoint, then re-check the UID and link.
      attempts += 1
      retry if attempts < 2
      raise Error, "Google profile could not be saved"
    end
  end

  private

  def authoritative_email?(email)
    # https://developers.google.com/identity/gsi/web/guides/verify-google-id-token
    # email_verified alone does not prove current ownership of third-party email.
    email.end_with?("@gmail.com") || @claims["hd"].is_a?(String) && @claims["hd"].present?
  end
end
