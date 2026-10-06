class EventsController < ApplicationController
  before_action :require_officer, only: [ :new, :create, :edit, :update ]
  before_action :set_event, only: [ :show, :edit, :update ]

  def index
    @events = Event.includes(:event_type).order(date: :desc, name: :asc)
  end

  def show
    @attendances = @event.attendances.includes(:member).order(:created_at) if officer?
  end

  def new
    @event = Event.new
  end

  def create
    @event = Event.new(event_params)

    if save_event
      redirect_to @event, notice: "Event created.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    @event.assign_attributes(event_params)

    if save_event
      redirect_to @event, notice: "Event updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def save_event
    Event.transaction(requires_new: true) { @event.save }
  rescue ActiveRecord::RecordNotUnique
    # Another request may create the same typed category after our validation.
    raise unless @event.event_type&.new_record?

    existing_type = EventType.where("lower(name) = lower(?)", @event.event_type.name).first
    raise unless existing_type

    @event.event_type = existing_type
    @event.save
  end

  def set_event
    @event = Event.find(params[:id])
  end

  def event_params
    attributes = params.require(:event).permit(:name, :date, :event_type, :location, :description, :status)
    if attributes.key?(:event_type)
      attributes[:event_type] = EventType.from_name(attributes[:event_type])
    end
    attributes
  end
end
