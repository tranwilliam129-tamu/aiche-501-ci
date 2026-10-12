require "rails_helper"

RSpec.describe "Member directory name search", type: :request do
  include_context "sample records"

  def result_profile_paths
    response.parsed_body.css("tbody td:first-child a").map { |link| link["href"] }
  end

  context "as an officer" do
    before do
      sign_in_as("officer")
      member
      other_member
    end

    it "[A5T-7][Sunny day] offers a labeled GET search form" do
      get members_path

      form = response.parsed_body.at_css("form[role='search']")
      expect(form["action"]).to eq(members_path)
      expect(form["method"]).to eq("get")
      input = form.at_css("input[type='search'][name='q']")
      expect(form.at_css("label[for='#{input['id']}']").text).to eq("Search members by name")
    end

    [ "ale", "MORGAN", "Alex Morgan", "  morgan   aLeX  " ].each do |query|
      it "[A5T-7][Sunny day] finds the matching profile for #{query.inspect}" do
        get members_path, params: { q: query }

        expect(response).to have_http_status(:ok)
        expect(result_profile_paths).to eq([ member_path(member) ])
        expect(response.parsed_body.at_css("input[name='q']")["value"]).to eq(query.squish)
        expect(response.body).not_to include(other_member.email)
      end
    end

    it "[A5T-7][Sunny day] displays every match in directory order and links to the selected profile" do
      second_match = Member.create!(first_name: "Alexandra", last_name: "Adams",
        email: "alexandra@example.com", role: member_role)
      get members_path, params: { q: "alex" }

      expect(result_profile_paths).to eq([ member_path(second_match), member_path(member) ])
      selected_link = response.parsed_body.at_css("tbody a[href='#{member_path(second_match)}']")
      expect(selected_link.text).to eq("Alexandra Adams")
      get selected_link["href"]
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("h1").text).to eq("Alexandra Adams")
      expect(response.body).to include(second_match.email)
      expect(response.body).not_to include(member.email)
    end

    it "[A5T-7][Rainy day] explains when no names match and offers a way to clear the search" do
      get members_path, params: { q: "NobodyHere" }

      expect(response).to have_http_status(:ok)
      expect(result_profile_paths).to be_empty
      expect(response.parsed_body.text).to include('No members found matching "NobodyHere".')
      expect(response.body).not_to include("No members yet.")
      clear_link = response.parsed_body.at_css("a[href='#{members_path}']:contains('Clear search')")
      expect(clear_link).to be_present
      get clear_link["href"]
      expect(result_profile_paths).to include(member_path(member), member_path(other_member))
      expect(response.parsed_body.at_css("input[name='q']")["value"]).to be_blank
    end

    it "[A5T-7][Sunny day] shows all members for an omitted or whitespace-only query" do
      [ nil, " \t\n " ].each do |query|
        get members_path, params: { q: query }
        expect(result_profile_paths).to include(member_path(member), member_path(other_member))
        expect(response.body).not_to include("Clear search", "No members found")
      end
    end

    it "[A5T-7][Sunny day] matches a Google display name only when the profile has no first or last name" do
      [ { first_name: nil, last_name: "" }, { first_name: " \t", last_name: "\n " } ].each do |names|
        member.update!(names.merge(google_name: "Sam Rivera"))
        get members_path, params: { q: "rivera" }
        expect(result_profile_paths).to eq([ member_path(member) ])
        expect(response.parsed_body.at_css("tbody td:first-child a").text).to eq("Sam Rivera")
      end

      member.update!(first_name: "Alex", last_name: "Morgan")
      get members_path, params: { q: "rivera" }
      expect(result_profile_paths).to be_empty
      get members_path, params: { q: "morgan" }
      expect(result_profile_paths).to eq([ member_path(member) ])
    end

    it "[A5T-7][Rainy day] treats SQL wildcard characters as literal name characters" do
      member.update!(first_name: "Alex%_", last_name: "Morgan")
      [ "%", "_", "%_" ].each do |query|
        get members_path, params: { q: query }
        expect(result_profile_paths).to eq([ member_path(member) ])
      end
    end

    it "[A5T-7][Rainy day] handles apostrophes safely without interpreting search text as SQL" do
      member.update!(last_name: "O'Connor")
      get members_path, params: { q: "o'conn" }
      expect(result_profile_paths).to eq([ member_path(member) ])
      get members_path, params: { q: "' OR 1=1 --" }
      expect(response).to have_http_status(:ok)
      expect(result_profile_paths).to be_empty
    end

    it "[A5T-7][Rainy day] escapes search text in the field and no-results message" do
      query = "<script>alert(1)</script>"
      get members_path, params: { q: query }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("input[name='q']")["value"]).to eq(query)
      expect(response.parsed_body.text).to include("No members found matching")
      expect(response.body).not_to include(query)
    end
  end

  it "[A5T-7][Sunny day] also permits Presidents to search" do
    sign_in_as("president")
    member
    get members_path, params: { q: "alex" }
    expect(response).to have_http_status(:ok)
    expect(result_profile_paths).to eq([ member_path(member) ])
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-7][Rainy day] blocks directory searches by #{role || 'anonymous visitors'}" do
      sign_in_as(role) if role
      member
      get members_path, params: { q: "alex" }
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).not_to include(member.email, "Search members by name")
    end
  end
end
