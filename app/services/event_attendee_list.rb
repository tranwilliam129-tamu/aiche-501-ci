class EventAttendeeList
  SORTS = { "name" => "Name (A–Z)", "name_desc" => "Name (Z–A)", "classification" => "Classification",
    "major" => "Major", "role" => "Role" }.freeze
  FILTERS = %w[attendee_search classification major role sort].freeze

  attr_reader :filters, :report

  def initialize(report, params = {})
    @report = report
    @filters = FILTERS.index_with do |key|
      value = params[key] || params[key.to_sym]
      raise AnalyticsFilters::Invalid, "Choose one value for each attendee filter." unless value.nil? || value.is_a?(String)
      value.to_s.strip.truncate(200, omission: "")
    end
    filters["sort"] = "name" if filters["sort"].blank?
    raise AnalyticsFilters::Invalid, "Choose a sort order from the list." unless SORTS.key?(filters["sort"])
  end

  def members
    @members ||= begin
      scope = report.attendees.joins(:role).includes(:role)
      if filters["attendee_search"].present?
        pattern = "%#{Member.sanitize_sql_like(filters['attendee_search'])}%"
        scope = scope.where("CONCAT_WS(' ', members.first_name, members.last_name, members.google_name, members.email) ILIKE ?", pattern)
      end
      %w[classification major].each do |field|
        next if filters[field].blank?
        # The column is selected only from this fixed list, never from user input.
        scope = scope.where("COALESCE(NULLIF(REGEXP_REPLACE(members.#{field}, '^[[:space:]]+|[[:space:]]+$', '', 'g'), ''), ?) = ?",
          AttendanceReport::NOT_PROVIDED, filters[field])
      end
      scope = scope.where(roles: { name: filters["role"] }) if filters["role"].present?
      records = scope.to_a
      records.sort_by! do |member|
        name = (member.full_name.presence || member.email).downcase
        primary = case filters["sort"]
        when "classification" then AttendanceReport.demographic_label(member.classification).downcase
        when "major" then AttendanceReport.demographic_label(member.major).downcase
        when "role" then member.role.name
        else name
        end
        [ primary, name, member.id ]
      end
      filters["sort"] == "name_desc" ? records.reverse : records
    end
  end

  def officers
    @officers ||= report.attendees.joins(:role).where(roles: { name: %w[officer president] }).includes(:role)
      .order(:last_name, :first_name, :id).to_a
  end

  def roles
    Role.where(id: report.attendees.select(:role_id)).order(:name).pluck(:name)
  end
end
