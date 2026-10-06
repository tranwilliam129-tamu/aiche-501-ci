require "rails_helper"

RSpec.describe "Event type management", type: :request do
  include_context "sample records"

  context "as an officer" do
    before { post role_path, params: { role: "officer" } }

    it "lists types with usage counts and disables deleting referenced types" do
      type = event.event_type
      unused_type = EventType.create!(name: "Social", description: "Meet other students")
      get event_types_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(type.name, unused_type.description)
      used_row = response.parsed_body.at_css("a[href='#{edit_event_type_path(type)}']").ancestors("tr").first
      expect(used_row.css("td")[2].text).to eq("1")
      expect(used_row.at_css('button')["disabled"]).to be_present
      unused_row = response.parsed_body.at_css("a[href='#{edit_event_type_path(unused_type)}']").ancestors("tr").first
      expect(unused_row.at_css('button')["disabled"]).to be_nil
    end

    it "offers a path to add the first event type" do
      EventType.delete_all
      get event_types_path

      expect(response.body).to include("No event types yet.")
      expect(response.parsed_body.at_css("a[href='#{new_event_type_path}']")).to be_present
    end

    it "creates a category and makes it available on the event form" do
      get new_event_type_path
      expect(response).to have_http_status(:ok)
      expect do
        post event_types_path, params: { event_type: { name: " Social ", description: "Meet other students" } }
      end.to change(EventType, :count).by(1)

      expect(response).to redirect_to(event_types_path)
      type = EventType.find_by!(name: "Social")
      expect(type.description).to eq("Meet other students")
      get new_event_path
      expect(response.parsed_body.at_css("select[name='event[event_type_id]'] option[value='#{type.id}']").text).to eq("Social")
    end

    it "rejects duplicate names regardless of case and keeps submitted details" do
      event
      expect do
        post event_types_path, params: { event_type: { name: " meeting ", description: "Keep this text" } }
      end.not_to change(EventType, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name has already been taken")
      expect(response.parsed_body.at_css('textarea[name="event_type[description]"]').text).to eq("Keep this text")
    end

    it "returns a validation error if concurrent creation reaches the unique constraint" do
      existing_type = event.event_type
      pending_type = EventType.new(name: existing_type.name.upcase)
      allow(EventType).to receive(:new).and_return(pending_type)
      allow(pending_type).to receive(:valid?).and_return(true)

      expect do
        post event_types_path, params: { event_type: { name: pending_type.name } }
      end.not_to change(EventType, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name has already been taken")
    end

    it "rejects a blank name without creating a category" do
      expect do
        post event_types_path, params: { event_type: { name: " " } }
      end.not_to change(EventType, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
    end

    it "renames a used type without changing event identities or attendance" do
      type = event.event_type
      attendance = event.attendances.create!(member: member)
      original_event = event.attributes
      get edit_event_type_path(type)
      expect(response.body).to include("Renaming this type updates its label on every event that uses it.")

      patch event_type_path(type), params: { event_type: { name: "Chapter Meeting", description: "Chapter-wide meetings" } }

      expect(response).to redirect_to(event_types_path)
      expect(type.reload).to have_attributes(name: "Chapter Meeting", description: "Chapter-wide meetings")
      expect(event.reload.attributes).to eq(original_event)
      expect(event.attendances).to contain_exactly(attendance)
      get event_path(event)
      expect(response.parsed_body.at_css(".eyebrow").text).to eq("Chapter Meeting")
    end

    it "rejects invalid edits without saving the accompanying description" do
      type = event.event_type
      original_attributes = type.attributes
      patch event_type_path(type), params: { event_type: { name: "", description: "Unsaved edit" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(type.reload.attributes).to eq(original_attributes)
      expect(response.parsed_body.at_css('textarea[name="event_type[description]"]').text).to eq("Unsaved edit")
    end

    it "deletes an unused type" do
      type = EventType.create!(name: "Unused type")
      expect { delete event_type_path(type) }.to change(EventType, :count).by(-1)

      expect(response).to redirect_to(event_types_path)
      follow_redirect!
      expect(response.body).to include("Event type deleted.")
    end

    it "blocks direct deletion of a referenced type and preserves its events" do
      type = event.event_type
      expect { delete event_type_path(type) }.not_to change(EventType, :count)

      expect(response).to redirect_to(event_types_path)
      expect(event.reload.event_type).to eq(type)
      follow_redirect!
      expect(response.body).to include("This event type is used by events and cannot be deleted.")
    end
  end

  [ nil, "member" ].each do |role|
    context(role ? "as a member" : "without a demo role") do
      before { post role_path, params: { role: role } if role }

      it "blocks every event-type management page" do
        type = event.event_type
        [ event_types_path, new_event_type_path, edit_event_type_path(type) ].each do |path|
          get path
          expect(response).to redirect_to(role ? root_path : role_path)
        end
      end

      it "blocks direct create, update, and delete requests" do
        type = event.event_type
        original_attributes = type.attributes
        expect do
          post event_types_path, params: { event_type: { name: "Unauthorized type" } }
          expect(response).to redirect_to(role ? root_path : role_path)
          patch event_type_path(type), params: { event_type: { name: "Unauthorized edit" } }
          expect(response).to redirect_to(role ? root_path : role_path)
          delete event_type_path(type)
          expect(response).to redirect_to(role ? root_path : role_path)
        end.not_to change(EventType, :count)
        expect(type.reload.attributes).to eq(original_attributes)
      end
    end
  end
end
