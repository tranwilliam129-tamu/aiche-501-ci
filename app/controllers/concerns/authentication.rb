module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user, :current_role, :officer?, :google_login_enabled?
    before_action :require_profile_completion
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

  def require_president
    require_login
    unless performed? || current_role == "president"
      redirect_to root_path, alert: "Only the president can import members.", status: :see_other
    end
  end

  def require_profile_completion
    return unless current_user&.profile_completion_required?
    return if request.path == edit_profile_path
    return if request.path == profile_path && request.patch?
    return if request.path == sign_out_path && request.delete?

    redirect_to edit_profile_path,
      alert: "Complete your profile before continuing.", status: :see_other
  end

  def require_officer
    require_login
    unless performed? || officer?
      redirect_to root_path, alert: "You are not authorized to access that page.", status: :see_other
    end
  end
end
