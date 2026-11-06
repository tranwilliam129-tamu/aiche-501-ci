class AnalyticsController < ApplicationController
  before_action :require_officer
  before_action :disable_report_cache

  def index
    @filters = AnalyticsFilters.new(params)
    @report = AttendanceReport.new(@filters.events)
    respond_to do |format|
      format.html do
        @event_types = EventType.order(:name)
        @event_options = Event.where.not(status: "canceled").order(date: :desc, name: :asc).pluck(:name, :date, :id)
      end
      format.csv do
        rows = [ [ "Event", "Date", "Event type", "Status", "Location", "Check-ins" ] ]
        rows += @report.events.map { |event| [ event.name, event.date, event.event_type.name, event.status.humanize, event.location, event.attendee_count ] }
        send_data ReportCsv.generate(rows), filename: "attendance-#{@filters.start_date}-to-#{@filters.end_date}.csv", type: "text/csv; charset=utf-8"
      end
    end
  rescue AnalyticsFilters::Invalid => error
    redirect_to analytics_path, alert: error.message, status: :see_other
  end

  def show
    @event = Event.includes(:event_type).find(params[:id])
    @report = AttendanceReport.new(Event.where(id: @event.id))
    @roster = EventAttendeeList.new(@report, params)
    @check_in_times = @event.attendances.group(:member_id).minimum(:created_at)
    @back_filters = AnalyticsFilters.new(params[:dashboard]).to_h if params[:dashboard].is_a?(ActionController::Parameters)
    respond_to do |format|
      format.html
      format.csv do
        rows = [ [ "Event", "Event date", "Name", "Email", "Classification", "Major", "Role", "Checked in (UTC)" ] ]
        rows += @roster.members.map do |member|
          [ @event.name, @event.date, member.full_name.presence || member.email, member.email,
            AttendanceReport.demographic_label(member.classification), AttendanceReport.demographic_label(member.major),
            member.role.name.humanize, @check_in_times[member.id]&.utc&.iso8601 ]
        end
        send_data ReportCsv.generate(rows), filename: "event-#{@event.id}-attendees.csv", type: "text/csv; charset=utf-8"
      end
    end
  rescue AnalyticsFilters::Invalid => error
    redirect_to event_summary_path(@event), alert: error.message, status: :see_other
  end

  private

  def disable_report_cache
    response.headers["Cache-Control"] = "no-store"
  end
end
