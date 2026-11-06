class MembersController < ApplicationController
  before_action :require_login
  before_action :require_officer, only: [ :index, :leaderboard, :new, :create, :update_role, :destroy ]
  before_action :require_president, only: [ :bulk_new, :bulk_create ]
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

  def leaderboard
    response.headers["Cache-Control"] = "no-store"
    @leaderboard_role = params.permit(:role)[:role].presence_in(%w[officer member student])
    members = Member.attendance_leaderboard
    if @leaderboard_role
      role_names = @leaderboard_role == "officer" ? %w[officer president] : [ @leaderboard_role ]
      members = members.joins(:role).where(roles: { name: role_names })
    end
    @members = members.to_a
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

  def bulk_new
    @emails = ""
    @role_name = "member"
  end

  def bulk_create
    @emails = params[:emails].to_s
    @role_name = params[:role_name].to_s
    email_list = @emails.split(",").map { |email| Member.normalize_value_for(:email, email) }.reject(&:blank?)
    allowed_roles = %w[student member officer]
    invalid_emails = email_list.uniq.reject { |email| email.match?(URI::MailTo::EMAIL_REGEXP) }

    if email_list.empty? || invalid_emails.any? || !allowed_roles.include?(@role_name)
      @bulk_error = if email_list.empty?
        "Enter at least one email address."
      elsif invalid_emails.any?
        "Check these invalid email addresses: #{invalid_emails.join(', ')}."
      else
        "Select Student, Member, or Officer."
      end
      return render :bulk_new, status: :unprocessable_content
    end

    role = Role.find_or_create_by!(name: @role_name)
    unique_emails = email_list.uniq
    existing_emails = Member.where(email: unique_emails).pluck(:email)
    new_emails = unique_emails - existing_emails

    Member.transaction do
      new_emails.each do |email|
        Member.create!(email: email, role: role, profile_completion_required: true)
      end
    end

    skipped_count = email_list.length - new_emails.length
    notice = "Added #{new_emails.length} #{'member'.pluralize(new_emails.length)}."
    notice += " Skipped #{skipped_count} duplicate #{'email'.pluralize(skipped_count)}."
    redirect_to members_path, notice: notice, status: :see_other
  rescue ActiveRecord::RecordNotUnique
    @bulk_error = "One or more accounts were added by another request. Please submit the list again."
    render :bulk_new, status: :unprocessable_content
  end

  def edit
  end

  def update
    @member.assign_attributes(profile_params)
    profile_completion_required = @member == current_user && @member.profile_completion_required?
    if profile_completion_required
      missing_fields = %i[first_name last_name major classification].select { |field| @member.public_send(field).blank? }
      if missing_fields.any?
        missing_fields.each { |field| @member.errors.add(field, :blank) }
        return render :edit, status: :unprocessable_content
      end
      @member.profile_completion_required = false
    end

    if @member.save
      redirect_to @member == current_user ? profile_path : member_path(@member),
        notice: "Profile updated.", status: :see_other
    else
      @member.profile_completion_required = true if profile_completion_required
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
