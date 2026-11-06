class CheckInCodesController < ApplicationController
  before_action :require_officer
  before_action :set_event

  def create
    save_code
  end

  def update
    save_code
  end

  private

  def save_code
    code = params.permit(:check_in_code)[:check_in_code]
    unless code.is_a?(String) && code.present?
      redirect_to @event, alert: "Enter a check-in code to save.", status: :see_other
      return
    end

    # Commit the update before reporting success; share the lock used by check-in.
    @event.with_lock { @event.update!(check_in_code: code) }
    redirect_to @event, notice: "Check-in code saved. Share it with attendees.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    redirect_to @event, alert: @event.errors.full_messages.to_sentence, status: :see_other
  rescue ActiveRecord::RecordNotUnique
    redirect_to @event, alert: "That check-in code is already used by another event. Choose a different code.", status: :see_other
  end

  def set_event
    @event = Event.find(params[:event_id])
  end
end
