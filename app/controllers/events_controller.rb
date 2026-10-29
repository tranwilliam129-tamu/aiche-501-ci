class EventsController < ApplicationController
  before_action :require_officer, only: [ :summary, :new, :create, :edit, :update ]
  before_action :set_event, only: [ :show, :edit, :update ]
  before_action :set_event_types, only: [ :new, :create, :edit, :update ]

  def index
    @events = Event.includes(:event_type).order(date: :desc, name: :asc)
  end

  def summary
    year = params[:year]
    year = year.strip if year.is_a?(String)
    year = Date.current.year.to_s if year.nil? || year == ""

    unless year.is_a?(String) && year.match?(/\A[0-9]{1,4}\z/) && year.to_i.between?(1, 9999)
      redirect_to summary_events_path, alert: "Choose a year between 1 and 9999.", status: :see_other
      return
    end

    @year = year.to_i
    @events = Event.in_year(@year).includes(:event_type).order(date: :desc, name: :asc)
    @total_events = @events.load.size
  end

  def show
    response.headers["Cache-Control"] = "no-store"
    @checked_in = current_user && @event.attendances.exists?(member: current_user)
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
