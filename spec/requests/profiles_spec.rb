require "rails_helper"

RSpec.describe "Profile viewing and editing", type: :request do
  include_context "sample records"

  let(:profile_attributes) do
    { first_name: "Taylor", last_name: "Lee", major: "Chemistry", classification: "Senior" }
  end

  it "[A5T-18][Rainy day] [A5T-22][Rainy day] blocks application access and incomplete updates until an imported member completes their profile" do
    imported = Member.create!(
      email: "imported@example.com", role: member_role, profile_completion_required: true
    )
    sign_in(imported)

    [ root_path, events_path, help_path, profile_path ].each do |path|
      get path
      expect(response).to redirect_to(edit_profile_path)
    end

    get edit_profile_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Complete your name, major, and classification")
    %w[first_name last_name major classification].each do |field|
      expect(response.parsed_body.at_css("[name='member[#{field}]']")["required"]).to be_present
    end

    patch profile_path, params: { member: { first_name: "Taylor" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(imported.reload.profile_completion_required).to be(true)

    patch profile_path, params: { member: profile_attributes }
    expect(response).to redirect_to(profile_path)
    expect(imported.reload).to have_attributes(profile_attributes.merge(profile_completion_required: false))
    get root_path
    expect(response).to have_http_status(:ok)
  end

  %w[student member officer president treasurer].each do |role|
    context "signed in as #{role}" do
      let!(:person) { sign_in_as(role) }

      it "[A5T-18][Sunny day] links to the member's own profile and edit page without showing other members' attendance" do
        person.attendances.create!(event: event)
        other_member.attendances.create!(event: other_event)
        get root_path
        expect(response.parsed_body.at_css("a[href='#{profile_path}']").text).to eq("My profile")

        get profile_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(person.email, person.role.name.humanize, event.name)
        expect(response.body).not_to include(other_member.email, other_event.name, "Save role")
        expect(response.parsed_body.at_css("a[href='#{edit_profile_path}']").text).to eq("Edit profile")
      end

      it "[A5T-18][Sunny day] [A5T-31][Sunny day] preselects the saved major, saves a changed major and profile details, and displays the update" do
        person.update!(major: "Chemical Engineering", classification: "Junior")
        attendance = person.attendances.create!(event: event)
        original_identity = person.attributes.slice("id", "email", "google_uid", "google_name", "role_id", "created_at")
        get edit_profile_path

        expect(response).to have_http_status(:ok)
        person.attributes.slice("first_name", "last_name", "major", "classification").each do |field, value|
          input = response.parsed_body.at_css("[name='member[#{field}]']")
          actual_value = input.name == "select" ? input.at_css("option[selected]")["value"] : input["value"]
          expect(actual_value).to eq(value)
          expect(input["required"]).to be_nil
        end
        expect(response.parsed_body.at_css("form[action='#{profile_path}'] input[name='_method']")["value"]).to eq("patch")
        %w[email role_id google_uid google_name].each do |field|
          expect(response.parsed_body.at_css("input[name='member[#{field}]'], select[name='member[#{field}]']")).to be_nil
        end

        patch profile_path, params: { member: profile_attributes }

        expect(response).to redirect_to(profile_path)
        expect(person.reload).to have_attributes(profile_attributes)
        expect(person.attributes.slice(*original_identity.keys)).to eq(original_identity)
        expect(person.attendances).to contain_exactly(attendance)
        follow_redirect!
        expect(response.body).to include("Profile updated.", "Taylor Lee", "Chemistry", "Senior")
      end

      it "[A5T-18][Sunny day] [A5T-31][Sunny day] allows saving a changed major and profile details through the member's own URL" do
        get member_path(person)
        expect(response).to have_http_status(:ok)
        get edit_member_path(person)
        expect(response).to have_http_status(:ok)
        patch member_path(person), params: { member: profile_attributes }
        expect(response).to redirect_to(profile_path)
        expect(person.reload).to have_attributes(profile_attributes)
      end

      it "[A5T-18][Rainy day] cannot change account identity, permissions, or attendance through profile editing" do
        attendance = person.attendances.create!(event: event)
        original = person.attributes.except("first_name", "updated_at")
        target_role = Role.find_or_create_by!(name: role == "president" ? "member" : "president")
        patch profile_path, params: { member: {
          first_name: "Edited", email: "imposter@gmail.com", role_id: target_role.id,
          google_uid: "forged", google_name: "Forged name", id: other_member.id,
          attendances_attributes: [ { id: attendance.id, _destroy: true } ]
        } }

        expect(response).to redirect_to(profile_path)
        expect(person.reload.first_name).to eq("Edited")
        expect(person.attributes.except("first_name", "updated_at")).to eq(original)
        expect(person.attendances).to contain_exactly(attendance)
      end
    end
  end

  it "[A5T-18][Rainy day] does not expose personal profile links to visitors" do
    get root_path
    expect(response.parsed_body.at_css("a[href='#{profile_path}']")).to be_nil
  end

  it "[A5T-18][Rainy day] requires login for all personal and member profile routes" do
    member
    [ profile_path, edit_profile_path, member_path(member), edit_member_path(member) ].each do |path|
      get path
      expect(response).to redirect_to(root_path)
    end
    [ profile_path, member_path(member) ].each do |path|
      expect { patch path, params: { member: profile_attributes } }.not_to change { member.reload.attributes }
      expect(response).to redirect_to(root_path)
    end
  end

  %w[student member treasurer].each do |role|
    it "[A5T-18][Rainy day] prevents #{role} from viewing or editing other people's profiles through direct requests" do
      sign_in_as(role)
      original = member.attributes
      [ member_path(member), edit_member_path(member) ].each do |path|
        get path
        expect(response).to redirect_to(root_path)
        follow_redirect!
        expect(response.body).not_to include(member.email, member.full_name)
      end
      [ :patch, :put ].each do |verb|
        public_send(verb, member_path(member), params: { member: profile_attributes, role: "officer" })
        expect(response).to redirect_to(root_path)
        expect(member.reload.attributes).to eq(original)
      end
    end
  end

  %w[officer president].each do |role|
    it "[A5T-31][Sunny day] lets #{role} change another member's major and profile details while preserving identity, role and attendance" do
      sign_in_as(role)
      attendance = member.attendances.create!(event: event)
      original = member.attributes.except(*profile_attributes.keys.map(&:to_s), "updated_at")
      get member_path(member)
      expect(response.parsed_body.at_css("a[href='#{edit_member_path(member)}']").text).to eq("Edit profile")
      get edit_member_path(member)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("form[action='#{member_path(member)}']")).to be_present

      patch member_path(member), params: { member: profile_attributes.merge(
        email: "changed@gmail.com", google_uid: "forged", role_id: Role.find_by!(name: role).id
      ) }

      expect(response).to redirect_to(member_path(member))
      expect(member.reload).to have_attributes(profile_attributes)
      expect(member.attributes.except(*profile_attributes.keys.map(&:to_s), "updated_at")).to eq(original)
      expect(member.attendances).to contain_exactly(attendance)
      follow_redirect!
      expect(response.body).to include("Profile updated.")
    end
  end

  it "[A5T-18][Rainy day] immediately revokes permission to edit others when an officer is demoted" do
    officer = sign_in_as("officer")
    get edit_member_path(member)
    expect(response).to have_http_status(:ok)
    officer.update!(role: member_role)
    expect do
      patch member_path(member), params: { member: profile_attributes }
    end.not_to change { member.reload.attributes }
    expect(response).to redirect_to(root_path)
    get edit_profile_path
    expect(response).to have_http_status(:ok)
  end

  it "[A5T-18][Rainy day] always targets the session user on /profile, even with forged query and body IDs" do
    sign_in(member)
    original_other = other_member.attributes
    get profile_path, params: { id: other_member.id }
    expect(response.body).to include(member.email)
    expect(response.body).not_to include(other_member.email)
    get edit_profile_path, params: { id: other_member.id }
    expect(response.body).to include(member.email)
    patch profile_path, params: { id: other_member.id, member_id: other_member.id,
      member: profile_attributes.merge(id: other_member.id) }
    expect(response).to redirect_to(profile_path)
    expect(member.reload).to have_attributes(profile_attributes)
    expect(other_member.reload.attributes).to eq(original_other)
  end

  it "[A5T-18][Rainy day] uses the member ID from the URL instead of an ID supplied in the request body" do
    sign_in(member)
    other_member
    expect do
      patch member_path(other_member), params: { id: member.id, member: profile_attributes }
    end.not_to change { other_member.reload.attributes }
    expect(response).to redirect_to(root_path)
  end

  it "[A5T-18][Sunny day] allows an incomplete profile to remain incomplete without saving placeholders" do
    person = sign_in_as("student")
    get profile_path
    expect(response.body).to include("Not provided")
    patch profile_path, params: { member: { first_name: "", last_name: "", major: "", classification: "" } }
    expect(response).to redirect_to(profile_path)
    expect(person.reload).to have_attributes(first_name: "", last_name: "", major: "", classification: "")
    follow_redirect!
    expect(response.parsed_body.at_css("h1").text).to eq(person.email)
  end

  it "[A5T-18][Rainy day] shows a legacy email validation error and preserves saved profile information when an update fails" do
    sign_in(member)
    # Legacy records may predate email-format validation.
    member.update_column(:email, "invalid-email")
    original = member.attributes
    patch profile_path, params: { member: profile_attributes }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Please correct the following:", "Email is invalid")
    expect(response.parsed_body.at_css('input[name="member[first_name]"]')["value"]).to eq("Taylor")
    expect(member.reload.attributes).to eq(original)
  end

  it "[A5T-18][Rainy day] requires CSRF protection on profile updates" do
    sign_in(member)
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    expect do
      patch profile_path, params: { member: profile_attributes }
    end.not_to change { member.reload.attributes }
    expect(response).to have_http_status(:unprocessable_content)

    get edit_profile_path
    token = response.parsed_body.at_css('meta[name="csrf-token"]')["content"]
    patch profile_path, params: { authenticity_token: token, member: profile_attributes }
    expect(response).to redirect_to(profile_path)
    expect(member.reload).to have_attributes(profile_attributes)
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end
end
