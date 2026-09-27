class AddStatusToEvents < ActiveRecord::Migration[8.0]
  def change
    add_column :events, :status, :string, default: "open", null: false
    add_check_constraint :events, "status IN ('open', 'rescheduled', 'canceled', 'finished')", name: "events_status_allowed"
  end
end
