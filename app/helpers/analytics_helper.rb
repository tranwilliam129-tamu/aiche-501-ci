module AnalyticsHelper
  def report_date(date)
    date ? date.strftime("%b %-d, %Y") : "Date not provided"
  end

  def report_percentage(value)
    number_to_percentage(value, precision: 1, strip_insignificant_zeros: true)
  end

  def report_event_name(event)
    event.name.presence || "Untitled event"
  end
end
