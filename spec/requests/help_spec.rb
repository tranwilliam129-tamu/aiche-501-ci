require "rails_helper"

RSpec.describe "Website usage guide", type: :request do
  include_context "sample records"

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "gives #{role || 'visitors'} the basic guide without officer instructions" do
      sign_in_as(role) if role
      get root_path

      guide_link = response.parsed_body.at_css("nav a[href='#{help_path}']")
      expect(guide_link.text).to eq("How to use")

      get guide_link["href"], params: { role: "officer" }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#basics-heading")).to be_present
      expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
      expect(response.body).not_to include("Administration and Maintenance", "Deploy Branch", "Config Vars")
      expect(response.parsed_body.at_css("main a[href='#{events_path}']")).to be_present
      [ members_path, event_types_path, summary_events_path ].each do |path|
        expect(response.parsed_body.css("a[href='#{path}']")).to be_empty
      end
      if role
        expect(response.parsed_body.at_css("main a[href='#{profile_path}']")).to be_present
      else
        expect(response.parsed_body.css("a[href='#{profile_path}']")).to be_empty
      end
    end
  end

  %w[officer president].each do |role|
    it "gives a #{role} the basics and management instructions with working tool links" do
      sign_in_as(role)
      get help_path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#basics-heading")).to be_present
      officer_guide = response.parsed_body.at_css("section[aria-labelledby='officer-guide-heading']")
      expect(officer_guide).to be_present
      expect(officer_guide.text).to include("Manage events", "Find and manage members", "Manage attendance", "View yearly totals")
      administration_guide = response.parsed_body.at_css("section[aria-labelledby='administration-heading']")
      expect(administration_guide).to be_present
      expect(administration_guide.text).to include("Administration and Maintenance", "Deploy Branch", "Config Vars")
      # The guide directs officers to Events; the summary button belongs there.
      expect(response.parsed_body.css("a[href='#{summary_events_path}']")).to be_empty
      paths = officer_guide.css("a[href]").map { |link| link["href"] }.uniq
      expect(paths).to contain_exactly(events_path, members_path, event_types_path)
      paths.each do |path|
        get path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  it "updates the guide when the signed-in user's stored role changes" do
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

  it "returns to the public guide after an officer signs out" do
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

  it "keeps the basic guide available when Google login is unconfigured" do
    allow(Rails.application.config.x).to receive(:google_login_enabled).and_return(false)

    get help_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Google login is currently unavailable.")
    expect(response.parsed_body.at_css("#basics-heading")).to be_present
    expect(response.parsed_body.at_css("#officer-guide-heading")).to be_nil
  end
end
