# Replace this session-based demo role with real authentication later.
module DemoAuthorization
  extend ActiveSupport::Concern

  ROLES = %w[member officer].freeze

  included do
    helper_method :current_role, :officer?
    before_action :require_role
  end

  private

  def current_role
    session[:role] if ROLES.include?(session[:role])
  end

  def officer?
    current_role == "officer"
  end

  def require_role
    redirect_to role_path, alert: "Choose a demo role to continue." unless current_role
  end

  def require_officer
    unless officer?
      redirect_to root_path, alert: "You are not authorized to access that page.", status: :see_other
    end
  end
end
