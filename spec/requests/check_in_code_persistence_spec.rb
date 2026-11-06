require "rails_helper"

RSpec.describe "Saving an event code across committed requests", type: :request do
  # An outer test transaction can conceal a save that gets rolled back in a real request.
  self.use_transactional_tests = false

  before do
    @new_roles = []
    roles = %w[officer student].map do |name|
      Role.find_by(name: name) || Role.create!(name: name).tap { |role| @new_roles << role }
    end
    suffix = SecureRandom.hex(8)
    @officer = Member.create!(email: "code-officer-#{suffix}@example.com", role: roles.first)
    @attendee = Member.create!(email: "code-attendee-#{suffix}@example.com", role: roles.last)
    @event_type = EventType.create!(name: "Code persistence #{suffix}")
    @event = Event.create!(name: "Code persistence workshop", event_type: @event_type,
      date: Date.current, location: "Campus")
  end

  after do
    Attendance.where(event_id: @event.id).delete_all if @event
    @event&.destroy!
    @attendee&.destroy!
    @officer&.destroy!
    @event_type&.destroy!
    @new_roles.each(&:destroy!)
  end

  it "[A5T-25][Sunny day] commits the chosen code, updates the page after a Turbo form submission, and accepts that code for attendance" do
    expect(ActiveRecord::Base.connection.transaction_open?).to be(false)
    sign_in(@officer)
    code = "WORKSHOP-#{@event.id}"
    patch event_check_in_code_path(@event), params: { check_in_code: code.downcase },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }
    expect(response).to redirect_to(event_path(@event))

    # Read through a separate database connection, beyond the request's transaction.
    saved_code = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection { Event.find(@event.id).check_in_code }
    end.value
    expect(saved_code).to eq(code)
    follow_redirect!
    expect(response.body).to include("Check-in code saved")
    expect(response.parsed_body.at_css(".check-in-code").text).to eq(code)
    expect(response.parsed_body.at_css("form[action='#{event_attendances_path(@event)}']")).to be_present
    expect(response.body).not_to include("Check-in is not available yet")

    get event_path(@event)
    expect(response.parsed_body.at_css(".check-in-code").text).to eq(code)
    sign_in(@attendee)
    get event_path(@event)
    expect(response.body).not_to include(code, "event_check_in_code")
    expect do
      post event_attendances_path(@event), params: { check_in_code: code }
    end.to change { @event.attendances.where(member: @attendee).count }.from(0).to(1)
    expect do
      post event_attendances_path(@event), params: { check_in_code: code }
    end.not_to change(Attendance, :count)
    follow_redirect!
    expect(response.body).to include("already checked in")
  end
end
