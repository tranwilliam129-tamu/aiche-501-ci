require "rails_helper"

RSpec.describe "Member management", type: :request do
  include_context "sample records"

  let(:member_attributes) do
    { first_name: "Ava", last_name: "Johnson", email: "  AVA.JOHNSON@example.com  ",
      major: "Chemical Engineering", classification: "Sophomore" }
  end

  context "as an officer" do
    before { post role_path, params: { role: "officer" } }

    it "shows the add form and a delete action with an attendance warning" do
      member
      get members_path

      expect(response.parsed_body.at_css("a[href='#{new_member_path}']").text).to eq("Add member")
      delete_form = response.parsed_body.at_css("form[action='#{member_path(member)}']")
      expect(delete_form.at_css('input[name="_method"]')["value"]).to eq("delete")
      expect(delete_form["data-turbo-confirm"]).to include(member.full_name, "attendance records")

      get new_member_path

      expect(response).to have_http_status(:ok)
      %w[first_name last_name email major classification].each do |field|
        expect(response.parsed_body.at_css("input[name='member[#{field}]']")).to be_present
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

  [ nil, "member" ].each do |role|
    context(role ? "as a member" : "without a demo role") do
      before do
        post role_path, params: { role: role } if role
        member.attendances.create!(event: event)
      end

      it "blocks the add member page" do
        get new_member_path

        expect(response).to redirect_to(role ? root_path : role_path)
      end

      it "blocks creating a member through a direct request" do
        expect do
          post members_path, params: { member: member_attributes }
        end.not_to change(Member, :count)

        expect(response).to redirect_to(role ? root_path : role_path)
      end

      it "blocks changing a person's role through a direct request" do
        president = Role.find_or_create_by!(name: "president")
        expect do
          patch update_role_member_path(member), params: { member: { role_id: president.id } }
        end.not_to change { member.reload.attributes }

        expect(response).to redirect_to(role ? root_path : role_path)
      end

      it "blocks deleting a member and their attendance through a direct request" do
        expect do
          delete member_path(member)
        end.not_to change { [ Member.count, Attendance.count ] }

        expect(response).to redirect_to(role ? root_path : role_path)
      end
    end
  end
end
