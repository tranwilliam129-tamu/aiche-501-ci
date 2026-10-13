class HomeController < ApplicationController
  def index
    @events = Event.includes(:event_type).where(date: Date.current..).order(:date, :name).limit(3)
  end
end
