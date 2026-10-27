require "rails_helper"

RSpec.describe "Yearly event summaries", type: :request do
  include_context "sample records"
  include ActiveSupport::Testing::TimeHelpers

  around do |example|
    travel_to(Time.zone.local(2026, 7, 15, 12)) { example.run }
  end

  def record_event(name, date, **attributes)
    Event.create!(name: name, date: date, location: "Campus",
      event_type: EventType.from_name("Meeting"), **attributes)
  end

  context "as an officer" do
    before { sign_in_as("officer") }

    it "[A5T-8][Sunny day] defaults to the current calendar year and provides a GET year filter" do
      event
      other_event.update!(date: Date.new(2025, 7, 15))

      get summary_events_path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-events-heading").text).to eq("Total events in 2026")
      expect(response.parsed_body.at_css("#total-events").text).to eq("1")
      form = response.parsed_body.at_css("form.year-filter")
      expect(form["action"]).to eq(summary_events_path)
      expect(form["method"]).to eq("get")
      expect(form.at_css('input[name="year"]')["value"]).to eq("2026")
    end

    it "[A5T-8][Sunny day] includes both year boundaries and excludes adjacent years and undated legacy events" do
      first = record_event("First day", Date.new(2024, 1, 1), created_at: Time.zone.local(2023, 12, 1))
      last = record_event("Last day", Date.new(2024, 12, 31))
      leap_day = record_event("Leap day", Date.new(2024, 2, 29))
      record_event("Previous year", Date.new(2023, 12, 31))
      record_event("Next year", Date.new(2025, 1, 1))
      event.update_column(:date, nil)

      get summary_events_path, params: { year: 2024 }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-events").text).to eq("3")
      links = response.parsed_body.css(".card-grid h2 a")
      expect(links.map(&:text)).to eq([ "Last day", "Leap day", "First day" ])
      expect(links.map { |link| link["href"] }).to eq([ last, leap_day, first ].map { |record| event_path(record) })
      expect(response.parsed_body.at_css('input[name="year"]')["value"]).to eq("2024")
      expect(response.body).to include("Total events in 2024", "Current year")

      get links.first["href"]

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("h1").text).to eq("Last day")
    end

    it "[A5T-8][Sunny day] counts every status, including future events and events without attendance" do
      Event::STATUSES.each_with_index do |status, index|
        record_event("#{status.humanize} event", Date.new(2026, 12, index + 1), status: status)
      end

      get summary_events_path, params: { year: 2026 }

      expect(response.parsed_body.at_css("#total-events").text).to eq("4")
      expect(response.parsed_body.css(".card-grid article").size).to eq(4)
      expect(response.body).to include("Includes all statuses, including canceled and upcoming events.")
    end

    it "[A5T-8][Sunny day] counts event records once regardless of attendance or duplicate names" do
      event.attendances.create!(member: member)
      event.attendances.create!(member: other_member)
      other_event.update!(name: event.name, date: event.date)

      get summary_events_path, params: { year: 2026 }

      expect(response.parsed_body.at_css("#total-events").text).to eq("2")
      expect(response.parsed_body.css(".card-grid h2 a").map { |link| link["href"] }).to contain_exactly(
        event_path(event), event_path(other_event)
      )
    end

    it "[A5T-8][Rainy day] shows zero and a useful message for a year without events" do
      event

      get summary_events_path, params: { year: 2020 }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-events").text).to eq("0")
      expect(response.parsed_body.at_css(".empty-state").text).to include("No events recorded for 2020.")
      expect(response.parsed_body.css(".card-grid article")).to be_empty
      expect(response.parsed_body.at_css("main a[href='#{events_path}']").text).to eq("Back to events")
      expect(response.parsed_body.at_css("main a[href='#{summary_events_path}']").text).to eq("Current year")
    end

    it "[A5T-8][Rainy day] works when there are no event records at all" do
      get summary_events_path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-events").text).to eq("0")
      expect(response.body).to include("No events recorded for 2026.")
    end

    it "[A5T-8][Sunny day] reflects newly recorded events and date changes without losing attendance" do
      get summary_events_path, params: { year: 2026 }
      expect(response.parsed_body.at_css("#total-events").text).to eq("0")

      attendance = event.attendances.create!(member: member)
      get summary_events_path, params: { year: 2026 }
      expect(response.parsed_body.at_css("#total-events").text).to eq("1")

      patch event_path(event), params: { event: { date: "2027-01-01", status: "rescheduled" } }
      expect(response).to redirect_to(event_path(event))

      get summary_events_path, params: { year: 2026 }
      expect(response.parsed_body.at_css("#total-events").text).to eq("0")
      get summary_events_path, params: { year: 2027 }
      expect(response.parsed_body.at_css("#total-events").text).to eq("1")
      expect(event.reload.attendances).to contain_exactly(attendance)
    end

    [ "", "   " ].each do |year|
      it "[A5T-8][Sunny day] defaults a blank year of #{year.inspect} to the current year" do
        get summary_events_path, params: { year: year }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css("#total-events-heading").text).to eq("Total events in 2026")
      end
    end

    it "[A5T-8][Sunny day] ignores surrounding whitespace in a year" do
      get summary_events_path, params: { year: " 2024 " }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#total-events-heading").text).to eq("Total events in 2024")
    end

    [ "0", "-1", "10000", "2026extra", "2026.5", [ "2026" ], { value: "2026" } ].each do |year|
      it "[A5T-8][Rainy day] recovers gracefully from an invalid year of #{year.inspect}" do
        get summary_events_path, params: { year: year }

        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(summary_events_path)
        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Choose a year between 1 and 9999.")
        expect(response.parsed_body.at_css('input[name="year"]')["value"]).to eq("2026")
      end
    end
  end

  %w[officer president].each do |role|
    it "[A5T-8][Sunny day] lets a #{role} open the summary from Reports or Events" do
      sign_in_as(role)

      get root_path
      expect(response.parsed_body.at_css("nav .reports-menu a[href='#{summary_events_path}']").text).to eq("Yearly summary")
      get events_path
      expect(response.parsed_body.at_css("main a[href='#{summary_events_path}']").text).to eq("Yearly summary")
      get summary_events_path
      expect(response).to have_http_status(:ok)
    end
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-8][Rainy day] denies direct summary access to #{role || 'anonymous visitors'} and hides the links" do
      sign_in_as(role) if role

      get summary_events_path, params: { year: 2026, role: "officer" }
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include(role ? "You are not authorized to access that page." : "Sign in with Google to continue.")

      [ root_path, events_path ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.css("a[href='#{summary_events_path}']")).to be_empty
      end
    end
  end

  it "[A5T-8][Rainy day] revokes summary access when an officer's stored role changes" do
    officer = sign_in_as("officer")
    get summary_events_path
    expect(response).to have_http_status(:ok)

    officer.update!(role: member_role)
    get summary_events_path
    expect(response).to redirect_to(root_path)
  end
end
