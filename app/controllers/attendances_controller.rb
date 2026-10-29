class AttendancesController < ApplicationController
  before_action :require_login
  before_action :require_officer, only: [ :manual, :destroy ]
  before_action :set_event
  rate_limit to: 10, within: 1.minute, by: -> { current_user.id }, only: :create,
    with: -> { redirect_to @event, alert: "Too many check-in attempts. Wait one minute and try again.", status: :see_other }

  def create
    # Serialize code verification with replacement so an old code cannot slip through.
    @event.with_lock do
      if @event.check_in_code.blank?
        redirect_to @event, alert: "Check-in is not available yet. Ask an officer to generate a code.", status: :see_other
      elsif !@event.valid_check_in_code?(params.permit(:check_in_code)[:check_in_code])
        redirect_to @event, alert: "Enter the correct check-in code for this event. Ask an officer if you need it.", status: :see_other
      else
        record_attendance(current_user)
      end
    end
  end

  def manual
    email = Member.normalize_value_for(:email, params.permit(:email)[:email].to_s)

    if email.blank?
      redirect_to @event, alert: "Enter the member's email address.", status: :see_other
      return
    end

    member = Member.find_by(email: email)
    unless member
      redirect_to @event, alert: "No member was found with that email address. Ask an officer for help.", status: :see_other
      return
    end

    record_attendance(member)
  end

  def destroy
    @event.attendances.find(params[:id]).destroy!
    redirect_to @event, notice: "Attendance removed.", status: :see_other
  end

  private

  def record_attendance(member)
    attendance = @event.attendances.build(member: member)
    if Attendance.transaction(requires_new: true) { attendance.save }
      redirect_to @event, notice: "Check-in successful. Attendance recorded.", status: :see_other
    else
      redirect_to @event, alert: "This member is already checked in to this event.", status: :see_other
    end
  rescue ActiveRecord::RecordNotUnique
    # The unique database index also protects against simultaneous check-ins.
    redirect_to @event, alert: "This member is already checked in to this event.", status: :see_other
  end

  def set_event
    @event = Event.find(params[:event_id])
  end
end
