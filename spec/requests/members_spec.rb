require "rails_helper"

RSpec.describe "Member management", type: :request do
  include_context "sample records"

  let(:member_attributes) do
    { first_name: "Ava", last_name: "Johnson", email: "  AVA.JOHNSON@example.com  ",
      major: "Chemical Engineering", classification: "Sophomore" }
  end

  context "as an officer" do
    before { sign_in_as("officer") }

    it "[A5T-31][Sunny day] shows the add form with major and classification dropdowns and a delete action with an attendance warning" do
      member
      get members_path

      expect(response.parsed_body.at_css("a[href='#{new_member_path}']").text).to eq("Add member")
      expect(response.parsed_body.at_css("a[href='#{bulk_new_members_path}']")).to be_nil
      delete_form = response.parsed_body.at_css("form[action='#{member_path(member)}']")
      expect(delete_form.at_css('input[name="_method"]')["value"]).to eq("delete")
      expect(delete_form["data-turbo-confirm"]).to include(member.full_name, "attendance records")

      get new_member_path

      expect(response).to have_http_status(:ok)
      %w[first_name last_name email].each do |field|
        expect(response.parsed_body.at_css("input[name='member[#{field}]']")).to be_present
      end
      %w[major classification].each do |field|
        expect(response.parsed_body.at_css("select[name='member[#{field}]']")).to be_present
      end
    end

    it "adds a member to the directory and normalizes their email" do
      expect do
        post members_path, params: { member: member_attributes }
      end.to change(Member, :count).by(1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(members_path)
      expect(Member.find_by!(email: "ava.johnson@example.com")).to have_attributes(
        first_name: "Ava", last_name: "Johnson", major: "Chemical Engineering", classification: "Sophomore", role: member_role
      )
      follow_redirect!
      expect(response.body).to include("Member added.", "Ava Johnson", "ava.johnson@example.com")
    end

    it "accepts an existing role when adding a member" do
      president = Role.find_or_create_by!(name: "president")
      post members_path, params: { member: member_attributes.merge(role_id: president.id) }

      expect(response).to redirect_to(members_path)
      expect(Member.find_by!(email: "ava.johnson@example.com").role).to eq(president)
    end

    it "lists all stored roles and defaults new members to Member" do
      %w[student officer president treasurer].each { |name| Role.find_or_create_by!(name: name) }
      get new_member_path

      options = response.parsed_body.css('select[name="member[role_id]"] option')
      expect(options.map(&:text)).to include("Member", "Student", "Officer", "President", "Treasurer")
      expect(response.parsed_body.at_css('select[name="member[role_id]"] option[selected]')["value"]).to eq(member_role.id.to_s)
    end

    it "retains a selected role when other profile fields are invalid" do
      student = Role.find_or_create_by!(name: "student")
      post members_path, params: { member: member_attributes.merge(role_id: student.id, email: "invalid") }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css('select[name="member[role_id]"] option[selected]')["value"]).to eq(student.id.to_s)
    end

    [ "", -1, "invalid" ].each do |role_id|
      it "rejects adding a person with role ID #{role_id.inspect}" do
        expect do
          post members_path, params: { member: member_attributes.merge(role_id: role_id) }
        end.not_to change(Member, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Role must exist")
      end
    end

    it "updates only the role while preserving profile details and attendance" do
      attendance = member.attendances.create!(event: event)
      original_profile = member.attributes.except("role_id", "updated_at")
      president = Role.find_or_create_by!(name: "president")

      patch update_role_member_path(member), params: { member: { role_id: president.id, first_name: "Unwanted edit" } }

      expect(response).to redirect_to(member_path(member))
      expect(member.reload.role).to eq(president)
      expect(member.attributes.except("role_id", "updated_at")).to eq(original_profile)
      expect(member.attendances).to contain_exactly(attendance)
      follow_redirect!
      expect(response.body).to include("Role updated.")
      expect(response.parsed_body.at_css('select[name="member[role_id]"] option[selected]')["value"]).to eq(president.id.to_s)
      expect(response.parsed_body.at_css("dt:contains('Role') + dd").text).to eq("President")
      get members_path
      expect(response.parsed_body.css("td").map(&:text)).to include("President")
    end

    [ "", nil, -1, "invalid" ].each do |role_id|
      it "rejects changing a role to #{role_id.inspect} and keeps the profile and attendance visible" do
        member.attendances.create!(event: event)

        expect do
          patch update_role_member_path(member), params: { member: { role_id: role_id } }
        end.not_to change { member.reload.attributes }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Role must exist", event.name)
        expect(response.parsed_body.at_css("dt:contains('Role') + dd").text).to eq("Member")
      end
    end

    it "shows validation errors and preserves the submitted fields" do
      expect do
        post members_path, params: { member: member_attributes.merge(email: "invalid", major: "") }
      end.not_to change(Member, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Please correct the following:", "Email is invalid", "Major")
      expect(response.parsed_body.at_css('input[name="member[first_name]"]')["value"]).to eq("Ava")
    end

    it "rejects an email that already belongs to a member" do
      member

      expect do
        post members_path, params: { member: member_attributes.merge(email: " #{member.email.upcase} ") }
      end.not_to change(Member, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email has already been taken")
    end

    it "deletes a member and their attendance while preserving other members and events" do
      attendance = member.attendances.create!(event: event)
      other_attendance = other_member.attendances.create!(event: event)

      expect do
        delete member_path(member)
      end.to change(Member, :count).by(-1).and change(Attendance, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(members_path)
      expect(Member.exists?(member.id)).to be(false)
      expect(Attendance.exists?(attendance.id)).to be(false)
      expect(Attendance.exists?(other_attendance.id)).to be(true)
      expect(Member.exists?(other_member.id)).to be(true)
      expect(Event.exists?(event.id)).to be(true)
      follow_redirect!
      expect(response.body).to include("Member and their attendance records deleted.")
      expect(response.body).not_to include(member.email)
    end

    it "deletes a member without attendance records" do
      member

      expect do
        delete member_path(member)
      end.to change(Member, :count).by(-1)

      expect(response).to redirect_to(members_path)
    end
  end

  context "as the president" do
    before { sign_in_as("president") }

    it "[A5T-22][Sunny day] shows the multiple-member form with only the supported roles" do
      get members_path
      expect(response.parsed_body.at_css("a[href='#{bulk_new_members_path}']").text).to eq("Add Multiple members")

      get bulk_new_members_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("separated by commas")
      options = response.parsed_body.css('select[name="role_name"] option').map { |option| option["value"] }
      expect(options).to eq(%w[student member officer])
      expect(options).not_to include("president")
    end

    it "[A5T-22][Rainy day] creates one incomplete profile per new email and skips duplicates" do
      existing_member = member
      expect do
        post bulk_create_members_path, params: {
          emails: " new.person@example.com, NEW.PERSON@example.com, #{existing_member.email} ",
          role_name: "officer"
        }
      end.to change(Member, :count).by(1)

      imported = Member.find_by!(email: "new.person@example.com")
      expect(imported).to have_attributes(
        first_name: nil, last_name: nil, major: nil, classification: nil,
        google_uid: nil, profile_completion_required: true
      )
      expect(imported.role.name).to eq("officer")
      expect(response).to redirect_to(members_path)
      follow_redirect!
      expect(response.body).to include("Added 1 member.", "Skipped 2 duplicate emails.")
    end

    it "[A5T-22][Rainy day] rejects invalid emails and president role without creating any profiles" do
      [ [ "valid@example.com, invalid-email", "member" ],
        [ "valid@example.com", "president" ] ].each do |emails, role_name|
        expect do
          post bulk_create_members_path, params: { emails: emails, role_name: role_name }
        end.not_to change(Member, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expected_error = emails.include?("invalid") ? "Check these invalid email addresses" : "Select Student, Member, or Officer"
        expect(response.body).to include(expected_error)
      end
    end

    it "[A5T-22][Rainy day] rejects an empty email list" do
      expect do
        post bulk_create_members_path, params: { emails: " ,  ", role_name: "member" }
      end.not_to change(Member, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Enter at least one email address.")
    end
  end

  [ "officer", "member", "student" ].each do |role|
    it "[A5T-22][Rainy day] does not allow a #{role} to access bulk enrollment" do
      sign_in_as(role)
      get bulk_new_members_path
      expect(response).to redirect_to(root_path)
      expect(response.body).not_to include("Add Multiple members")

      expect do
        post bulk_create_members_path, params: { emails: "new@example.com", role_name: "officer" }
      end.not_to change(Member, :count)
      expect(response).to redirect_to(root_path)
    end
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    context(role ? "as a #{role}" : "without signing in") do
      before do
        sign_in_as(role) if role
        member.attendances.create!(event: event)
      end

      it "blocks the add member page" do
        get new_member_path

        expect(response).to redirect_to(root_path)
      end

      it "blocks creating a member through a direct request" do
        expect do
          post members_path, params: { member: member_attributes }
        end.not_to change(Member, :count)

        expect(response).to redirect_to(root_path)
      end

      it "blocks changing a person's role through a direct request" do
        president = Role.find_or_create_by!(name: "president")
        expect do
          patch update_role_member_path(member), params: { member: { role_id: president.id } }
        end.not_to change { member.reload.attributes }

        expect(response).to redirect_to(root_path)
      end

      it "blocks deleting a member and their attendance through a direct request" do
        expect do
          delete member_path(member)
        end.not_to change { [ Member.count, Attendance.count ] }

        expect(response).to redirect_to(root_path)
      end
    end
  end
end
