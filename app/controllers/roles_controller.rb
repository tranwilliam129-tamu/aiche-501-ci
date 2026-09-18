class RolesController < ApplicationController
  skip_before_action :require_role

  def show
  end

  def create
    if DemoAuthorization::ROLES.include?(params[:role])
      session[:role] = params[:role]
      redirect_to root_path, notice: "You are now viewing as #{current_role.capitalize}.", status: :see_other
    else
      flash.now[:alert] = "Please choose Member or Officer."
      render :show, status: :unprocessable_content
    end
  end
end
