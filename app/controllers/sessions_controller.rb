class SessionsController < ApplicationController
  def create
    return unavailable unless google_login_enabled?

    member = GoogleSignIn.call(request.env["omniauth.auth"])
    reset_session
    session[:member_id] = member.id
    destination = member.profile_completion_required? ? edit_profile_path : root_path
    redirect_to destination, notice: "Signed in successfully.", status: :see_other
  rescue GoogleSignIn::Error
    failure
  end

  def failure
    redirect_to root_path,
      alert: "Google sign-in was canceled or could not be completed. Please try again or ask an officer for help.",
      status: :see_other
  end

  def unavailable
    redirect_to root_path, alert: "Google login is unavailable. Please contact an officer.", status: :see_other
  end

  def destroy
    reset_session
    redirect_to root_path, notice: "Signed out successfully.", status: :see_other
  end
end
