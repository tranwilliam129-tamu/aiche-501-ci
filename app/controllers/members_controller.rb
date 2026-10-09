class MembersController < ApplicationController
  before_action :require_login
  before_action :require_officer, only: [ :index, :new, :create, :update_role, :destroy ]
  before_action :set_member, only: [ :show, :edit, :update, :update_role, :destroy ]
  before_action :require_profile_access, only: [ :show, :edit, :update ]
  before_action :set_roles, only: [ :new, :create, :show, :update_role ], if: :officer?

  def index
    @query = params.permit(:q)[:q].to_s.squish
    @members = Member.search_by_name(@query).includes(:role).order(:last_name, :first_name)
  end

  def show
    set_attendances
  end

  def new
    @member = Member.new(role: Role.find_by!(name: "member"))
  end

  def create
    @member = Member.new(role: Role.find_by!(name: "member"))
    @member.assign_attributes(member_params)

    if @member.save
      redirect_to members_path, notice: "Member added.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @member.update(profile_params)
      redirect_to @member == current_user ? profile_path : member_path(@member),
        notice: "Profile updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def update_role
    if @member == current_user
      redirect_to @member, alert: "You cannot change your own role.", status: :see_other
      return
    end

    if @member.update(role_id: params.require(:member).permit(:role_id)[:role_id])
      redirect_to @member, notice: "Role updated.", status: :see_other
    else
      set_attendances
      render :show, status: :unprocessable_content
    end
  end

  def destroy
    @member.destroy!
    redirect_to members_path, notice: "Member and their attendance records deleted.", status: :see_other
  end

  private

  def set_member
    # /profile always refers to the signed-in user, regardless of submitted IDs.
    member_id = request.path_parameters[:id]
    @member = member_id ? Member.find(member_id) : current_user
    @saved_role = @member.role
  end

  def require_profile_access
    unless @member == current_user || officer?
      redirect_to root_path, alert: "You are not authorized to access that page.", status: :see_other
    end
  end

  def set_roles
    @roles = Role.order(:name)
  end

  def set_attendances
    @attendances = @member.attendances.includes(:event).order(created_at: :desc)
  end

  def member_params
    params.require(:member).permit(:first_name, :last_name, :email, :major, :classification, :role_id)
  end

  def profile_params
    # Account identity and role changes are not part of profile editing.
    params.require(:member).permit(:first_name, :last_name, :major, :classification)
  end
end
