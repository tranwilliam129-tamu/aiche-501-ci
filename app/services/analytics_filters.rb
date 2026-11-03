class AnalyticsFilters
  class Invalid < StandardError; end

  PERIODS = { "week" => "This week", "month" => "This month", "semester" => "This semester",
    "year" => "This year", "custom" => "Custom date range" }.freeze
  KEYS = %w[period start_date end_date event_type_id event_id search].freeze

  attr_reader :period, :start_date, :end_date, :event_type_id, :event_id, :search

  def initialize(params = {}, today: Time.current.in_time_zone("America/Chicago").to_date)
    @values = KEYS.index_with do |key|
      value = params[key] || params[key.to_sym]
      raise Invalid, "Choose one value for each filter." unless value.nil? || value.is_a?(String)
      value.to_s.strip
    end
    @period = @values["period"].presence || "semester"
    raise Invalid, "Choose a time period from the list." unless PERIODS.key?(period)

    @start_date, @end_date = date_range(today)
    @event_type_id = selected_id("event_type_id", EventType)
    @event_id = selected_id("event_id", Event)
    @search = @values["search"].truncate(200, omission: "")
  end

  def events
    scope = Event.where(date: start_date..end_date).where.not(status: "canceled")
    scope = scope.where(event_type_id: event_type_id) if event_type_id
    scope = scope.where(id: event_id) if event_id
    scope = scope.where("events.name ILIKE ?", "%#{Event.sanitize_sql_like(search)}%") if search.present?
    scope
  end

  def to_h
    { period: period, start_date: start_date.iso8601, end_date: end_date.iso8601,
      event_type_id: event_type_id, event_id: event_id, search: search }.compact_blank
  end

  private

  def date_range(today)
    case period
    when "week" then [ today.beginning_of_week(:monday), today.end_of_week(:monday) ]
    when "month" then [ today.beginning_of_month, today.end_of_month ]
    when "year" then [ today.beginning_of_year, today.end_of_year ]
    when "semester"
      first, last = if today.month <= 5
        [ 1, 5 ]
      elsif today.month <= 7
        [ 6, 7 ]
      else
        [ 8, 12 ]
      end
      [ Date.new(today.year, first, 1), Date.new(today.year, last, 1).end_of_month ]
    when "custom"
      first, last = %w[start_date end_date].map do |key|
        raw = @values[key]
        raise Invalid, "Enter both dates in YYYY-MM-DD format." unless raw.match?(/\A\d{4}-\d{2}-\d{2}\z/)
        Date.iso8601(raw)
      end
      raise Invalid, "The end date must be on or after the start date." if last < first
      unless first.year.positive? && last <= first.advance(years: 10)
        raise Invalid, "Choose a date range of no more than ten years, starting in year 0001 or later."
      end
      [ first, last ]
    end
  rescue Date::Error
    raise Invalid, "Enter valid calendar dates for your custom range."
  end

  def selected_id(key, model)
    value = @values[key].presence
    return unless value
    unless value.match?(/\A[1-9]\d{0,17}\z/) && model.exists?(id: value)
      raise Invalid, "Choose an existing #{key == 'event_id' ? 'event' : 'event type'} or clear the filters."
    end
    value.to_i
  end
end
