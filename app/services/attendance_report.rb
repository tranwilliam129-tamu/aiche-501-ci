class AttendanceReport
  NOT_PROVIDED = "Not provided".freeze
  CLASSIFICATIONS = %w[Freshman Sophomore Junior Senior Graduate].freeze

  attr_reader :scope

  def initialize(events)
    @scope = events
  end

  def events
    @events ||= scope.left_joins(:attendances).includes(:event_type)
      .select("events.*, COUNT(DISTINCT attendances.member_id) AS attendee_count")
      .group("events.id").order(:date, :name, :id).to_a
  end

  def total_events
    events.size
  end

  def total_attendance
    events.sum(&:attendee_count)
  end

  def attendees
    Member.where(id: Attendance.where(event_id: scope.select(:id)).select(:member_id))
  end

  def unique_attendees
    @unique_attendees ||= attendees.count
  end

  def average_attendance
    total_events.zero? ? 0.0 : total_attendance.fdiv(total_events)
  end

  def highest_events
    return [] if events.empty?
    maximum = events.map(&:attendee_count).max
    events.select { |event| event.attendee_count == maximum }
  end

  def lowest_events
    return [] if events.empty?
    minimum = events.map(&:attendee_count).min
    events.select { |event| event.attendee_count == minimum }
  end

  def breakdown(field)
    raise ArgumentError unless %i[classification major].include?(field)
    @breakdowns ||= {}
    @breakdowns[field] ||= begin
      counts = Hash.new(0)
      attendees.group(field).count.each { |label, count| counts[self.class.demographic_label(label)] += count }
      counts.sort_by do |label, count|
        if field == :classification
          [ label == NOT_PROVIDED ? 1 : 0, CLASSIFICATIONS.index(label) || CLASSIFICATIONS.size, label.downcase ]
        else
          [ label == NOT_PROVIDED ? 1 : 0, -count, label.downcase ]
        end
      end.map { |label, count| { label: label, count: count, percentage: unique_attendees.zero? ? 0.0 : count.fdiv(unique_attendees) * 100 } }
    end
  end

  def event_types
    events.group_by { |event| event.event_type.name }.map do |label, records|
      { label: label, count: records.sum(&:attendee_count) }
    end.sort_by { |row| [ -row[:count], row[:label].downcase ] }
  end

  def trend(start_date, end_date)
    # Bound chart density while retaining zero-attendance intervals.
    days = (end_date - start_date).to_i
    unit = days <= 31 ? :day : (days <= 120 ? :week : :month)
    buckets = Hash.new(0)
    events.each { |event| buckets[bucket_date(event.date, unit)] += event.attendee_count if event.date }
    cursor = bucket_date(start_date, unit)
    rows = []
    while cursor <= end_date
      finish = case unit
      when :day then cursor
      when :week then cursor + 6
      else cursor.end_of_month
      end
      first, last = [ cursor, start_date ].max, [ finish, end_date ].min
      label = first == last ? first.strftime("%b %-d, %Y") : "#{first.strftime('%b %-d, %Y')} – #{last.strftime('%b %-d, %Y')}"
      rows << { label: label, count: buckets[cursor] }
      cursor = unit == :month ? cursor.next_month : finish + 1
    end
    rows
  end

  def self.demographic_label(value)
    value.to_s.strip.presence || NOT_PROVIDED
  end

  private

  def bucket_date(date, unit)
    case unit
    when :day then date
    when :week then date.beginning_of_week(:monday)
    else date.beginning_of_month
    end
  end
end
