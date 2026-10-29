class AllowCustomEventCheckInCodes < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :events, name: "events_check_in_code_format"
    change_column :events, :check_in_code, :string, limit: 32
    add_check_constraint :events, "check_in_code IS NULL OR check_in_code ~ '^[A-Z0-9-]{4,32}$'",
      name: "events_check_in_code_format"
  end

  def down
    if connection.select_value("SELECT EXISTS (SELECT 1 FROM events WHERE check_in_code !~ '^[A-Z0-9]{8}$')")
      raise ActiveRecord::MigrationError, "Custom check-in codes cannot fit the old format. Change them to 8 letters or numbers before rolling back."
    end

    remove_check_constraint :events, name: "events_check_in_code_format"
    change_column :events, :check_in_code, :string, limit: 8
    add_check_constraint :events, "check_in_code IS NULL OR check_in_code ~ '^[A-Z0-9]{8}$'",
      name: "events_check_in_code_format"
  end
end
