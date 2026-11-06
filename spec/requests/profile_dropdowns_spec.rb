require "rails_helper"

RSpec.describe "Profile dropdowns", type: :request do
  include_context "sample records"

  def select_for(field)
    response.parsed_body.at_css("select[name='member[#{field}]']")
  end

  def selected_value(field)
    select_for(field).at_css("option[selected]")["value"]
  end

  it "[A5T-18][Sunny day] [A5T-31][Sunny day] offers labeled, optional selects to a newly registered Google user without changing their identity" do
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth
    post google_sign_in_path
    follow_redirect!
    person = Member.find_by!(google_uid: "google-123")
    expect(person.role.name).to eq("student")
    original_identity = person.attributes.slice("id", "email", "google_uid", "role_id")

    get edit_profile_path
    %w[major classification].each do |field|
      select = select_for(field)
      expect(select).to be_present
      expect(response.parsed_body.at_css("label[for='#{select['id']}']")).to be_present
      expect(response.parsed_body.at_css("##{select['aria-describedby']}")).to be_present
      expect(select["required"]).to be_nil
      expect(select.at_css("option")["value"]).to eq("")
      expect(response.parsed_body.at_css("input[name='member[#{field}]']")).to be_nil
    end
    expect(select_for(:major).css("option").map(&:text)).to include("Computer Science", "General Engineering", "Other")
    expect(select_for(:classification).css("option").drop(1).map(&:text)).to eq([
      "Freshman", "Sophomore", "Junior", "Senior", "Graduate Student (Master's)",
      "Graduate Student (Doctoral)", "Non-Degree Seeking", "Other / Prefer Not to Say"
    ])

    patch profile_path, params: { member: { major: "Computer Science", classification: "Graduate Student (Master's)" } }
    expect(response).to redirect_to(profile_path)
    expect(person.reload).to have_attributes(major: "Computer Science", classification: "Graduate Student (Master's)")
    expect(person.attributes.slice(*original_identity.keys)).to eq(original_identity)
    delete sign_out_path
    sign_in(person)
    get edit_profile_path
    expect(selected_value(:major)).to eq("Computer Science")
    expect(selected_value(:classification)).to eq("Graduate Student (Master's)")
  end

  [ [ "Polymer Science", "Graduate" ], [ "chemical engineering", "junior" ],
    [ "  Applied Physics  ", " Class of 2027 " ] ].each do |major, classification|
    it "[A5T-18][Sunny day] [A5T-31][Sunny day] round-trips legacy values #{major.inspect} and #{classification.inspect} without rewriting them" do
      member.update!(major: major, classification: classification)
      attendance = member.attendances.create!(event: event)
      sign_in(member)
      original_identity = member.attributes.slice("id", "email", "google_uid", "role_id")

      get edit_profile_path
      expect(selected_value(:major)).to eq(major)
      expect(selected_value(:classification)).to eq(classification)
      patch profile_path, params: { member: { first_name: "Updated", major: selected_value(:major),
        classification: selected_value(:classification) } }
      expect(response).to redirect_to(profile_path)
      expect(member.reload).to have_attributes(major: major, classification: classification)
      expect(member.attributes.slice(*original_identity.keys)).to eq(original_identity)
      expect(member.attendances).to contain_exactly(attendance)
      follow_redirect!
      expect(response.parsed_body.at_css("dt:contains('Major') + dd").text).to eq(major)
      expect(response.parsed_body.at_css("dt:contains('Classification') + dd").text).to eq(classification)
    end
  end

  %w[officer president].each do |role|
    it "[A5T-31][Sunny day] lets a #{role} create and edit a member using the same dropdowns" do
      sign_in_as(role)
      get new_member_path
      expect(select_for(:major).css("option").map(&:text)).to include("Space Engineering", "Finance")
      expect(select_for(:classification).css("option").map(&:text)).to include("Non-Degree Seeking")

      post members_path, params: { member: { email: "dropdown@example.com", major: "Space Engineering",
        classification: "Non-Degree Seeking", role_id: member_role.id } }
      expect(response).to redirect_to(members_path)
      person = Member.find_by!(email: "dropdown@example.com")
      expect(person).to have_attributes(major: "Space Engineering", classification: "Non-Degree Seeking")
      get edit_member_path(person)
      expect(selected_value(:major)).to eq("Space Engineering")
      expect(selected_value(:classification)).to eq("Non-Degree Seeking")
      patch member_path(person), params: { member: { major: "Finance", classification: "Graduate Student (Doctoral)" } }
      expect(response).to redirect_to(member_path(person))
      expect(person.reload).to have_attributes(major: "Finance", classification: "Graduate Student (Doctoral)")
    end
  end

  it "[A5T-18][Rainy day] [A5T-31][Rainy day] [A5T-22][Rainy day] preserves selected values after failed creation and failed profile completion" do
    sign_in_as("officer")
    post members_path, params: { member: { email: "invalid", major: "Business", classification: "Senior" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(selected_value(:major)).to eq("Business")
    expect(selected_value(:classification)).to eq("Senior")

    imported = Member.create!(email: "incomplete@gmail.com", role: member_role, profile_completion_required: true)
    sign_in(imported)
    patch profile_path, params: { member: { major: "General Engineering", classification: "Freshman" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(selected_value(:major)).to eq("General Engineering")
    expect(selected_value(:classification)).to eq("Freshman")
    expect(imported.reload).to have_attributes(major: nil, classification: nil, profile_completion_required: true)
  end

  it "[A5T-18][Rainy day] [A5T-31][Rainy day] keeps dropdown selections after an existing profile fails validation" do
    sign_in(member)
    member.update_column(:email, "invalid")
    patch profile_path, params: { member: { major: "Accounting", classification: "Other / Prefer Not to Say" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(selected_value(:major)).to eq("Accounting")
    expect(selected_value(:classification)).to eq("Other / Prefer Not to Say")
    expect(member.reload).to have_attributes(major: "Chemical Engineering", classification: "Junior")
  end

  it "[A5T-18][Rainy day] [A5T-31][Rainy day] escapes legacy values in dropdowns" do
    member.update!(major: '<script>alert("major")</script>', classification: '<script>alert("class")</script>')
    sign_in(member)
    get edit_profile_path
    expect(select_for(:major).css("script")).to be_empty
    expect(select_for(:classification).css("script")).to be_empty
    expect(selected_value(:major)).to eq(member.major)
    expect(selected_value(:classification)).to eq(member.classification)
  end
end
