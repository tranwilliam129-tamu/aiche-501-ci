class EventsController < ApplicationController
  before_action :require_officer, only: [ :new, :create, :edit, :update ]
  before_action :set_event, only: [ :show, :edit, :update ]
  before_action :set_event_types, only: [ :new, :create, :edit, :update ]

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

    if @event.save
      redirect_to @event, notice: "Event created.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @event.update(event_params)
      redirect_to @event, notice: "Event updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_event
    @event = Event.find(params[:id])
  end

  def set_event_types
    @event_types = EventType.order(:name)
  end

  def event_params
    params.require(:event).permit(:name, :date, :event_type_id, :location, :description, :status)
  end
end
