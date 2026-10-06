class MembersController < ApplicationController
  before_action :require_officer

  def index
    @members = Member.order(:last_name, :first_name)
  end

  def show
    @member = Member.find(params[:id])
    @attendances = @member.attendances.includes(:event).order(created_at: :desc)
  end

  def new
    @member = Member.new
  end

  def create
    @member = Member.new(member_params.merge(role: Role.find_by!(name: "member")))

    if @member.save
      redirect_to members_path, notice: "Member added.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    Member.find(params[:id]).destroy!
    redirect_to members_path, notice: "Member and their attendance records deleted.", status: :see_other
  end

  private

  def member_params
    params.require(:member).permit(:first_name, :last_name, :email, :major, :classification)
  end
end
