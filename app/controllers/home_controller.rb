class HomeController < ApplicationController
  def index
    @events = Event.where(date: Date.current..).order(:date, :name).limit(3)
  end
end
