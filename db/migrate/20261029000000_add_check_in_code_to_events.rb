class AddCheckInCodeToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :check_in_code, :string, limit: 8
    add_index :events, :check_in_code, unique: true
    add_check_constraint :events, "check_in_code IS NULL OR check_in_code ~ '^[A-Z0-9]{8}$'",
      name: "events_check_in_code_format"
  end
end
