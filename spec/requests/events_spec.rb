require "rails_helper"

RSpec.describe "Officer event management", type: :request do
  include_context "sample records"

  before { post role_path, params: { role: "officer" } }

  it "creates an event" do
    expect do
      post events_path, params: { event: { name: "Service Day", date: "2026-10-02", event_type: "Service", location: "Aggie Park", description: "Help our community." } }
    end.to change(Event, :count).by(1)

    expect(response).to redirect_to(event_path(Event.order(:created_at).last))
    follow_redirect!
    expect(response.body).to include("Event created.", "Service Day", "Aggie Park")
  end

  it "updates an event" do
    patch event_path(event), params: { event: { name: "Updated Meeting", location: "Room 200" } }

    expect(response).to redirect_to(event_path(event))
    expect(event.reload).to have_attributes(name: "Updated Meeting", location: "Room 200")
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
