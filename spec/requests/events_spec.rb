require "rails_helper"

RSpec.describe "Officer event management", type: :request do
  include_context "sample records"

  let(:service_type) { EventType.from_name("Service").tap(&:save!) }

  before { sign_in_as("officer") }

  it "[A5T-17][Sunny day] lists saved categories, selects the current type, and shows it on event pages" do
    service_type
    get edit_event_path(event)

    options = response.parsed_body.css('select[name="event[event_type_id]"] option')
    expect(options.map { |option| [ option["value"], option.text ] }).to include(
      [ event.event_type_id.to_s, "Meeting" ], [ service_type.id.to_s, "Service" ]
    )
    expect(response.parsed_body.at_css('select[name="event[event_type_id]"] option[selected]')["value"]).to eq(event.event_type_id.to_s)
    expect(response.parsed_body.css('input[name="event[event_type]"]')).to be_empty
    [ root_path, events_path, event_path(event) ].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.css(".eyebrow").map(&:text)).to include(event.event_type.name)
    end
  end

  it "[A5T-17][Sunny day] uses the chosen category without creating another type" do
    type = event.event_type

    expect do
      post events_path, params: { event: { name: "Another meeting", date: Date.current,
        event_type_id: type.id, location: "Campus" } }
    end.to change(Event, :count).by(1).and change(EventType, :count).by(0)

    expect(Event.order(:id).last.event_type).to eq(type)
  end

  it "[A5T-17][Sunny day] changes category without renaming other events' shared type or losing attendance" do
    attendance = event.attendances.create!(member: member)
    shared_type = event.event_type
    other_event.update!(event_type: shared_type)
    new_type = EventType.create!(name: "Research Panel")

    patch event_path(event), params: { event: { event_type_id: new_type.id } }

    expect(response).to redirect_to(event_path(event))
    expect(event.reload.event_type.name).to eq("Research Panel")
    expect(other_event.reload.event_type).to eq(shared_type)
    expect(shared_type.reload.name).to eq("Meeting")
    expect(event.attendances).to contain_exactly(attendance)
  end

  it "[A5T-17][Rainy day] preserves the selected category and other inputs on validation errors" do
    service_type
    expect do
      post events_path, params: { event: { name: "Incomplete", event_type_id: service_type.id } }
    end.to change(Event, :count).by(0).and change(EventType, :count).by(0)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body.at_css('select[name="event[event_type_id]"] option[selected]')["value"]).to eq(service_type.id.to_s)
    expect(response.parsed_body.at_css('input[name="event[name]"]')["value"]).to eq("Incomplete")
  end

  [ "", nil, -1, "invalid" ].each do |type_id|
    it "[A5T-17][Rainy day] rejects an invalid category ID of #{type_id.inspect} without saving edits" do
      original_attributes = event.attributes
      expect do
        patch event_path(event), params: { event: { name: "Invalid update", event_type_id: type_id } }
      end.not_to change(EventType, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(event.reload.attributes).to eq(original_attributes)
    end
  end

  it "[A5T-17][Rainy day] does not create categories from the retired text parameter" do
    expect do
      post events_path, params: { event: { name: "Panel", date: Date.current,
        event_type: "Invented category", location: "Campus" } }
    end.to change(Event, :count).by(0).and change(EventType, :count).by(0)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "[A5T-17][Rainy day] explains how to add a category when no event types are available" do
    EventType.delete_all
    get new_event_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Add an event type before creating an event.")
    expect(response.parsed_body.at_css("a[href='#{event_types_path}']")).to be_present
    expect(response.parsed_body.at_css('input[type="submit"]')["disabled"]).to be_present
  end

  it "creates an event" do
    expect do
      post events_path, params: { event: { name: "Service Day", date: "2026-10-02", event_type_id: service_type.id, location: "Aggie Park", description: "Help our community." } }
    end.to change(Event, :count).by(1)

    expect(response).to redirect_to(event_path(Event.order(:created_at).last))
    expect(Event.order(:created_at).last.status).to eq("open")
    follow_redirect!
    expect(response.body).to include("Event created.", "Service Day", "Aggie Park")
  end

  it "updates an event" do
    patch event_path(event), params: { event: { name: "Updated Meeting", location: "Room 200" } }

    expect(response).to redirect_to(event_path(event))
    expect(event.reload).to have_attributes(name: "Updated Meeting", location: "Room 200")
  end

  it "creates an event with the chosen status" do
    post events_path, params: { event: { name: "Service Day", date: "2026-10-02", event_type_id: service_type.id, location: "Aggie Park", status: "rescheduled" } }

    created_event = Event.order(:created_at).last
    expect(response).to redirect_to(event_path(created_event))
    expect(created_event.status).to eq("rescheduled")
  end

  %w[rescheduled canceled finished].each do |status|
    it "marks an event as #{status} and allows reopening it" do
      patch event_path(event), params: { event: { status: status } }

      expect(response).to redirect_to(event_path(event))
      expect(event.reload.status).to eq(status)
      follow_redirect!
      expect(response.parsed_body.at_css(".status-badge").text).to eq(status.humanize)

      patch event_path(event), params: { event: { status: "open" } }

      expect(response).to redirect_to(event_path(event))
      expect(event.reload.status).to eq("open")
    end
  end

  it "reschedules the date and status together without losing attendance" do
    attendance = event.attendances.create!(member: member)
    new_date = Date.current + 7

    patch event_path(event), params: { event: { date: new_date.to_s, status: "rescheduled" } }

    expect(response).to redirect_to(event_path(event))
    expect(event.reload).to have_attributes(date: new_date, status: "rescheduled")
    expect(event.attendances).to contain_exactly(attendance)
  end

  it "shows the status choices and selects the current status on the event forms" do
    get new_event_path
    options = response.parsed_body.css('select[name="event[status]"] option')
    expect(options.map { |option| [ option["value"], option.text ] }).to eq([
      [ "open", "Open" ], [ "rescheduled", "Rescheduled" ], [ "canceled", "Canceled" ], [ "finished", "Finished" ]
    ])
    expect(response.parsed_body.at_css('select[name="event[status]"] option[selected]')["value"]).to eq("open")

    event.update!(status: "canceled")
    get edit_event_path(event)

    expect(response.parsed_body.at_css('select[name="event[status]"] option[selected]')["value"]).to eq("canceled")
  end

  [ "unknown", "", nil ].each do |status|
    it "rejects a status of #{status.inspect} without saving other edits" do
      expect do
        patch event_path(event), params: { event: { status: status, name: "Invalid update" } }
      end.not_to change { event.reload.attributes }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Status is not included in the list")
    end
  end

  it "shows validation errors without creating an invalid event" do
    expect do
      post events_path, params: { event: { name: "Incomplete" } }
    end.not_to change(Event, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Please correct the following:", "Date")
  end

  it "shows validation errors without saving invalid edits" do
    expect do
      patch event_path(event), params: { event: { date: "" } }
    end.not_to change { event.reload.date }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Please correct the following:")
  end
end

RSpec.describe "Event status visibility", type: :request do
  include_context "sample records"

  %w[member officer].each do |role|
    context "as a #{role}" do
      before { sign_in_as(role) }

      %w[open rescheduled canceled finished].each do |status|
        it "shows #{status} on the home page, events list, and event details" do
          event.update!(status: status)

          [ root_path, events_path, event_path(event) ].each do |path|
            get path

            expect(response).to have_http_status(:ok)
            expect(response.parsed_body.at_css(".status-badge--#{status}").text).to eq(status.humanize)
            expect(response.parsed_body.css('select[name="event[status]"]')).to be_empty
          end
        end
      end
    end
  end
end
