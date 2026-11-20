require "rails_helper"

RSpec.describe "Website usage guide", type: :request do
  include_context "sample records"

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-27][Rainy day] gives #{role || 'visitors'} the basic guide without officer instructions" do
      sign_in_as(role) if role
      get root_path

      guide_link = response.parsed_body.at_css("nav a[href='#{help_path}']")
      expect(guide_link.text).to eq("How to use")

      get guide_link["href"], params: { role: "president" }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#basics-heading")).to be_present
      expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
      expect(response.parsed_body.at_css("#president-guide-heading")).to be_nil
      expect(response.parsed_body.at_css("#registration-guide")).to be_present
      expect(response.parsed_body.at_css("#browse-events-guide")).to be_present
      expect(response.body).not_to include("Administration and Maintenance", "Deploy Branch", "Config Vars")
      expect(response.body).not_to include("Set or replace an event check-in code", "Manage attendance",
        "View an individual event's attendance", "Track member participation", "Bulk member enrollment via email")
      expect(response.parsed_body.at_css("main a[href='#{events_path}']")).to be_present
      [ members_path, event_types_path, summary_events_path, leaderboard_members_path, bulk_new_members_path, analytics_path ].each do |path|
        expect(response.parsed_body.css("a[href='#{path}']")).to be_empty
      end
      if role
        expect(response.parsed_body.at_css("main a[href='#{profile_path}']")).to be_present
        expect(response.body).to include("Check in to an event", "Your profile and account", "dropdowns", "Previously saved")
      else
        expect(response.parsed_body.css("a[href='#{profile_path}']")).to be_empty
        expect(response.parsed_body.at_css("#profile-guide")).to be_nil
      end
    end
  end

  %w[officer president].each do |role|
    it "[A5T-27][Sunny day] gives a #{role} the basics and management instructions with working tool links" do
      sign_in_as(role)
      get help_path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#basics-heading")).to be_present
      expect(response.body).to include("Check in to an event", "Your profile and account", "Register or sign in with Google")
      officer_guide = response.parsed_body.at_css("section[aria-labelledby='officer-guide-heading']")
      expect(officer_guide).to be_present
      expect(officer_guide.text).to include("Manage events", "Find and manage members", "Manage attendance", "View yearly totals")
      expect(officer_guide.text).to include("View an individual event's attendance", "Set or replace an event check-in code",
        "Change role", "Track member participation", "15 seconds", "not attendees")
      administration_guide = response.parsed_body.at_css("section[aria-labelledby='administration-heading']")
      expect(administration_guide).to be_present
      expect(administration_guide.text).to include("Administration and Maintenance", "Deploy Branch", "Config Vars")
      expect(response.parsed_body.at_css("nav a[href='#{summary_events_path}']")).to be_present
      paths = officer_guide.css("a[href]").map { |link| link["href"] }.uniq
      expect(paths).to contain_exactly(events_path, members_path, event_types_path, leaderboard_members_path, summary_events_path, analytics_path)
      paths.each do |path|
        get path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  it "[A5T-27][Sunny day] shows bulk enrollment only to the president, with an accessible tool link" do
    sign_in_as("president")
    get help_path

    guide = response.parsed_body.at_css("section[aria-labelledby='president-guide-heading']")
    expect(guide.text).to include("Bulk member enrollment via email", "duplicate emails",
      "Existing profiles and roles are kept", "complete their first name")
    get guide.at_css("a[href='#{bulk_new_members_path}']")["href"]
    expect(response).to have_http_status(:ok)
  end

  it "[A5T-27][Rainy day] keeps president instructions out of an officer's response, even with forged role parameters" do
    sign_in_as("officer")
    get help_path, params: { role: "president", current_role: "president" }

    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_present
    expect(response.parsed_body.at_css("#president-guide-heading")).to be_nil
    expect(response.body).not_to include("Bulk member enrollment via email", "Add Multiple members", bulk_new_members_path)
    get bulk_new_members_path
    expect(response).to redirect_to(root_path)
  end

  it "[A5T-27][Rainy day] does not cache role-specific help and revokes president instructions after demotion" do
    person = sign_in_as("president")
    get help_path
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.parsed_body.at_css('meta[name="turbo-cache-control"]')["content"]).to eq("no-cache")
    expect(response.parsed_body.at_css("#president-guide-heading")).to be_present

    person.update!(role: Role.find_or_create_by!(name: "officer"))
    get help_path
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_present
    expect(response.parsed_body.at_css("#president-guide-heading")).to be_nil
    expect(response.body).not_to include("Bulk member enrollment via email", bulk_new_members_path)
  end

  it "[A5T-27][Rainy day] updates the guide when the signed-in user's stored role changes" do
    person = sign_in_as("member")
    get help_path
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
    expect(response.parsed_body.at_css("#administration-heading")).to be_nil

    person.update!(role: Role.find_or_create_by!(name: "officer"))
    get help_path
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_present
    expect(response.parsed_body.at_css("#administration-heading")).to be_present

    person.update!(role: member_role)
    get help_path
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
    expect(response.parsed_body.at_css("#administration-heading")).to be_nil
  end

  it "[A5T-27][Sunny day] returns to the public guide after an officer signs out" do
    sign_in_as("officer")
    get help_path
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_present
    expect(response.parsed_body.at_css("#administration-heading")).to be_present

    delete sign_out_path
    get help_path

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
    expect(response.parsed_body.at_css("#administration-heading")).to be_nil
    expect(response.parsed_body.css("a[href='#{profile_path}']")).to be_empty
  end

  it "[A5T-27][Rainy day] keeps the basic guide available when Google login is unconfigured" do
    allow(Rails.application.config.x).to receive(:google_login_enabled?).and_return(false) if false
    allow(Rails.application.config.x).to receive(:google_login_enabled).and_return(false)

    get help_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Google login is currently unavailable.")
    expect(response.parsed_body.at_css("#basics-heading")).to be_present
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
  end
end
# End of help request specs
