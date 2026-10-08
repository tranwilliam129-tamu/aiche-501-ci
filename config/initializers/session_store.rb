# A new cookie name also retires existing demo-role sessions.
Rails.application.config.session_store :cookie_store,
  key: "_aiche_attendance_session", httponly: true, same_site: :lax,
  secure: Rails.env.production?, expire_after: 12.hours
