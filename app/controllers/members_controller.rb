class MembersController < ApplicationController
  before_action :require_officer

  def index
    @members = Member.order(:last_name, :first_name)
  end

  def show
    @member = Member.find(params[:id])
    @attendances = @member.attendances.includes(:event).order(created_at: :desc)
  end
end
