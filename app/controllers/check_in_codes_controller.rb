class CheckInCodesController < ApplicationController
  before_action :require_officer
  before_action :set_event

  def create
    @event.generate_check_in_code!
    redirect_to @event, notice: "Check-in code ready to share with attendees.", status: :see_other
  end

  def update
    @event.generate_check_in_code!(replace: true)
    redirect_to @event, notice: "Check-in code replaced. The previous code no longer works.", status: :see_other
  end

  private

  def set_event
    @event = Event.find(params[:event_id])
  end
end
