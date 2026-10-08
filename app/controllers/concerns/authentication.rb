module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user, :current_role, :officer?, :google_login_enabled?
  end

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = Member.includes(:role).find_by(id: session[:member_id]) if session[:member_id]
  end

  def current_role
    current_user&.role&.name
  end

  def officer?
    %w[officer president].include?(current_role)
  end

  def google_login_enabled?
    Rails.application.config.x.google_login_enabled
  end

  def require_login
    unless current_user
      redirect_to root_path, alert: "Sign in with Google to continue.", status: :see_other
    end
  end

  def require_officer
    require_login
    unless performed? || officer?
      redirect_to root_path, alert: "You are not authorized to access that page.", status: :see_other
    end
  end
end
