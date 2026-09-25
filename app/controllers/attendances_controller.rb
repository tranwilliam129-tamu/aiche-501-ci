class AttendancesController < ApplicationController
  before_action :require_officer, only: :destroy
  before_action :set_event

  def create
    email = params.permit(:email)[:email].to_s.strip.downcase

    if email.blank?
      redirect_to @event, alert: "Enter your email address.", status: :see_other
      return
    end

    member = Member.find_by(email: email)
    unless member
      redirect_to @event, alert: "No member was found with that email address. Ask an officer for help.", status: :see_other
      return
    end

    attendance = @event.attendances.build(member: member)
    if attendance.save
      redirect_to @event, notice: "Check-in successful. Attendance recorded.", status: :see_other
    else
      redirect_to @event, alert: "This member is already checked in to this event.", status: :see_other
    end
  rescue ActiveRecord::RecordNotUnique
    # The unique database index also protects against simultaneous check-ins.
    redirect_to @event, alert: "This member is already checked in to this event.", status: :see_other
  end

  def destroy
    @event.attendances.find(params[:id]).destroy!
    redirect_to @event, notice: "Attendance removed.", status: :see_other
  end

  private

  def set_event
    @event = Event.find(params[:event_id])
  end
end
