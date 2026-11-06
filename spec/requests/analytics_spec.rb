require "rails_helper"

RSpec.describe "Attendance analytics and individual event reports", type: :request do
  include_context "sample records"
  include ActiveSupport::Testing::TimeHelpers

  around { |example| travel_to(Time.zone.local(2026, 11, 1, 12)) { example.run } }

  def report_paths
    [ analytics_path, analytics_path(format: :csv), event_summary_path(event), event_summary_path(event, format: :csv) ]
  end

  %w[officer president].each do |role|
    it "[A5T-24][Sunny day] [A5T-4][Sunny day] allows a #{role} to open every report and export through the existing navigation" do
      sign_in_as(role)
      event.attendances.create!(member: member)
      report_paths.each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(response.headers["Cache-Control"]).to include("no-store")
      end
      get root_path
      expect(response.parsed_body.at_css("nav a[href='#{analytics_path}']")).to be_present
      get event_path(event)
      expect(response.parsed_body.at_css("main a[href='#{event_summary_path(event)}']")).to be_present
    end
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-24][Rainy day] [A5T-4][Rainy day] denies #{role || 'anonymous visitors'} direct HTML and CSV requests even with a forged role" do
      sign_in_as(role) if role
      event.attendances.create!(member: member)
      report_paths.each do |path|
        get path, params: { role: "president" }
        expect(response).to redirect_to(root_path)
        expect(response.body).not_to include(member.email)
      end
      get event_path(event)
      expect(response.parsed_body.css("a[href='#{event_summary_path(event)}']")).to be_empty
      expect(response.parsed_body.css("a[href='#{analytics_path}']")).to be_empty
    end
  end

  it "[A5T-24][Rainy day] [A5T-4][Rainy day] revokes access to both reports and CSVs when a stored officer role changes" do
    officer = sign_in_as("officer")
    get analytics_path
    expect(response).to have_http_status(:ok)
    officer.update!(role: member_role)
    report_paths.each do |path|
      get path
      expect(response).to redirect_to(root_path)
    end
  end

  context "as an officer" do
    before { sign_in_as("officer") }

    it "[A5T-24][Sunny day] renders the right totals, readable charts, and links to detailed reports" do
      event.attendances.create!(member: member)
      event.attendances.create!(member: other_member)
      other_event.attendances.create!(member: member)
      get analytics_path
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-attendance").text).to eq("3")
      expect(response.parsed_body.at_css("#unique-attendees").text).to eq("2")
      expect(response.parsed_body.at_css("#analytics-total-events").text).to eq("2")
      expect(response.parsed_body.at_css("#average-attendance").text).to eq("1.5")
      expect(response.parsed_body.css("#analytics-events tbody tr").size).to eq(2)
      expect(response.body).to include("Classification breakdown", "Major breakdown", "50%", "Attendance trend", "Attendance by event type")
      link = response.parsed_body.at_css("#analytics-events a")
      get link["href"]
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("main > .analytics-page > a")["href"]).to include("period=semester")
    end

    it "[A5T-24][Sunny day] applies all dashboard filters to statistics, demographics, charts, event rows, and export" do
      event.attendances.create!(member: member)
      other_event.attendances.create!(member: other_member)
      filters = { period: "custom", start_date: "2026-11-01", end_date: "2026-11-01",
        event_type_id: event.event_type_id.to_s, event_id: event.id.to_s, search: "CHAPTER" }
      get analytics_path, params: filters
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-attendance").text).to eq("1")
      expect(response.parsed_body.at_css("#unique-attendees").text).to eq("1")
      expect(response.parsed_body.at_css("#analytics-events").text).not_to include(other_event.name)
      expect(response.parsed_body.at_css("section[aria-labelledby='major-heading']").text).not_to include("Chemistry")
      get analytics_path(format: :csv), params: filters
      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include(event.name)
      expect(response.body).not_to include(other_event.name)
    end

    it "[A5T-24][Sunny day] [A5T-4][Sunny day] shows helpful empty states with no events or with events but no check-ins" do
      get analytics_path
      expect(response.body).to include("No events match these filters")
      expect(response.parsed_body.at_css("#average-attendance").text).to eq("0.0")
      event
      get analytics_path
      expect(response.body).to include("No check-ins recorded for these events yet")
      expect(response.parsed_body.at_css("#analytics-total-events").text).to eq("1")
      get event_summary_path(event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No one has checked in to this event yet")
      expect(response.parsed_body.at_css("#event-attendee-total").text).to eq("0")
    end

    it "[A5T-24][Sunny day] [A5T-4][Sunny day] includes canceled attendance only in its labeled event report" do
      event.update!(status: "canceled")
      event.attendances.create!(member: member)
      get analytics_path
      expect(response.parsed_body.at_css("#total-attendance").text).to eq("0")
      get event_summary_path(event)
      expect(response.parsed_body.at_css("#event-attendee-total").text).to eq("1")
      expect(response.body).to include("This event is canceled.", "excluded from the analytics dashboard")
    end

    it "[A5T-4][Sunny day] shows event details, current demographics, and only the officers who actually attended" do
      president = Member.create!(email: "president@example.com", first_name: "Taylor", role: Role.find_or_create_by!(name: "president"))
      officer = Member.create!(email: "officer@example.com", first_name: "Jordan", role: Role.find_by!(name: "officer"))
      [ member, president, officer ].each { |person| event.attendances.create!(member: person) }
      get event_summary_path(event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(event.name, event.location, event.description, event.event_type.name)
      expect(response.parsed_body.at_css("#event-attendee-total").text).to eq("3")
      expect(response.parsed_body.at_css("#event-officer-total").text).to eq("2")
      expect(response.parsed_body.at_css(".report-officers").text).to include("Taylor", "Jordan", "President", "Officer")
      expect(response.parsed_body.at_css(".report-officers").text).not_to include("Alex", "Signed In")
      expect(response.parsed_body.at_css("section[aria-labelledby='classification-heading']").text).to include("33.3%", "66.7%", "Not provided")
      expect(response.parsed_body.css("#event-attendees tbody tr").size).to eq(3)
    end

    it "[A5T-4][Sunny day] combines attendee filters and preserves whole-event statistics and dashboard return filters" do
      event.attendances.create!(member: member)
      event.attendances.create!(member: other_member)
      filters = { attendee_search: "alex.morgan", classification: "Junior", major: "Chemical Engineering", role: "member", sort: "name_desc",
        dashboard: { period: "custom", start_date: "2026-11-01", end_date: "2026-11-30" } }
      get event_summary_path(event), params: filters
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#event-attendee-total").text).to eq("2")
      expect(response.parsed_body.css("#event-attendees tbody tr").size).to eq(1)
      expect(response.parsed_body.at_css("#event-attendees").text).to include(member.email)
      expect(response.parsed_body.at_css("#event-attendees").text).not_to include(other_member.email)
      expect(response.parsed_body.at_css("input[name='dashboard[period]']")["value"]).to eq("custom")
      get event_summary_path(event, format: :csv), params: filters
      expect(response.body).to include(member.email)
      expect(response.body).not_to include(other_member.email)
    end

    it "[A5T-4][Sunny day] supports missing demographics, names, location, date, and descriptions in legacy events" do
      member.update!(classification: " ", major: nil, first_name: nil, last_name: nil)
      event.update_columns(date: nil, location: nil, description: nil, name: nil)
      event.attendances.create!(member: member)
      get event_summary_path(event), params: { classification: "Not provided", major: "Not provided" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Untitled event", "Date not provided", "No description provided.", member.email)
      expect(response.parsed_body.css("#event-attendees tbody tr").size).to eq(1)
    end

    it "[A5T-4][Sunny day] sorts attendee names in both directions and shows no matches without losing event totals" do
      event.attendances.create!(member: member)
      event.attendances.create!(member: other_member)
      get event_summary_path(event), params: { sort: "name_desc" }
      expect(response.parsed_body.css("#event-attendees tbody th").map(&:text)).to eq([ "Priya Patel", "Alex Morgan" ])
      get event_summary_path(event), params: { sort: "name" }
      expect(response.parsed_body.css("#event-attendees tbody th").map(&:text)).to eq([ "Alex Morgan", "Priya Patel" ])
      get event_summary_path(event), params: { attendee_search: "%_" }
      expect(response.body).to include("No attendees match this view")
      expect(response.parsed_body.at_css("#event-attendee-total").text).to eq("2")
    end

    [ { period: [ "year" ] }, { event_id: "999999999999999999" }, { search: { value: "bad" } },
      { period: "custom", start_date: "bad", end_date: "2026-01-01" } ].each do |params|
      it "[A5T-24][Rainy day] recovers from invalid dashboard filters #{params.inspect}" do
        get analytics_path, params: params
        expect(response).to redirect_to(analytics_path)
        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css(".flash-alert")).to be_present
      end
    end

    it "[A5T-4][Rainy day] recovers from malformed roster filters without an exception or unsafe query" do
      [ { sort: "name; DROP TABLE members" }, { major: [ "Chemistry" ] }, { attendee_search: { bad: "value" } } ].each do |params|
        get event_summary_path(event), params: params
        expect(response).to redirect_to(event_summary_path(event))
      end
    end

    it "[A5T-4][Rainy day] returns 404 for an event that does not exist" do
      get event_summary_path(id: 999999999)
      expect(response).to have_http_status(:not_found)
    end

    it "[A5T-4][Rainy day] escapes user content in HTML and neutralizes formulas in CSV while quoting commas and newlines" do
      event.update!(name: '=HYPERLINK("bad")')
      member.update!(first_name: "<script>alert(1)</script>", major: "Chemistry, \"Applied\"\nScience")
      event.attendances.create!(member: member)
      get event_summary_path(event)
      expect(response.body).not_to include("<script>alert(1)</script>")
      get event_summary_path(event, format: :csv)
      expect(response.headers["Content-Disposition"]).to include("attachment", "event-#{event.id}-attendees.csv")
      expect(response.body).to include("\"'=HYPERLINK(\"\"bad\"\")\"", "\"Chemistry, \"\"Applied\"\"\nScience\"")
    end
  end
end
