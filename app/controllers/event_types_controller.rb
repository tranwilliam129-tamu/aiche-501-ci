class EventTypesController < ApplicationController
  before_action :require_officer
  before_action :set_event_type, only: [ :edit, :update, :destroy ]

  def index
    @event_types = EventType.order(:name)
    @event_counts = Event.group(:event_type_id).count
  end

  def new
    @event_type = EventType.new
  end

  def create
    @event_type = EventType.new(event_type_params)

    if save_event_type
      redirect_to event_types_path, notice: "Event type added.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    @event_type.assign_attributes(event_type_params)

    if save_event_type
      redirect_to event_types_path, notice: "Event type updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if EventType.transaction(requires_new: true) { @event_type.destroy }
      redirect_to event_types_path, notice: "Event type deleted.", status: :see_other
    else
      redirect_to event_types_path, alert: "This event type is used by events and cannot be deleted.", status: :see_other
    end
  rescue ActiveRecord::InvalidForeignKey
    # An event may start using this type after the model checks its associations.
    redirect_to event_types_path, alert: "This event type is used by events and cannot be deleted.", status: :see_other
  end

  private

  def set_event_type
    @event_type = EventType.find(params[:id])
  end

  def event_type_params
    params.require(:event_type).permit(:name, :description)
  end

  def save_event_type
    EventType.transaction(requires_new: true) { @event_type.save }
  rescue ActiveRecord::RecordNotUnique
    @event_type.errors.add(:name, :taken)
    false
  end
end
