require "rails_helper"
require Rails.root.join("db/migrate/20261029000001_allow_custom_event_check_in_codes")

RSpec.describe "Custom event check-in code migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migration) { AllowCustomEventCheckInCodes.new }

  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA custom_check_in_code_migration_spec")
        connection.schema_search_path = "custom_check_in_code_migration_spec"
        example.run
        raise ActiveRecord::Rollback
      end
    ensure
      connection.schema_search_path = original_path
      connection.schema_cache.clear!
    end
  end

  before do
    connection.create_table(:events) do |t|
      t.string :name
      t.string :check_in_code, limit: 8
    end
    connection.add_index :events, :check_in_code, unique: true
    connection.add_check_constraint :events, "check_in_code IS NULL OR check_in_code ~ '^[A-Z0-9]{8}$'",
      name: "events_check_in_code_format"
    connection.execute("INSERT INTO events (name, check_in_code) VALUES ('Existing event', 'ABCD2345'), ('No code yet', NULL)")
  end

  it "[A5T-25][Sunny day] preserves existing codes and supports rolling back while they still use the old format" do
    original_events = connection.select_all("SELECT * FROM events ORDER BY id").to_a
    migration.suppress_messages { migration.migrate(:up) }
    expect(connection.select_all("SELECT * FROM events ORDER BY id").to_a).to eq(original_events)
    expect(connection.columns(:events).find { |column| column.name == "check_in_code" }.limit).to eq(32)
    expect(connection.index_exists?(:events, :check_in_code, unique: true)).to be(true)

    migration.suppress_messages { migration.migrate(:down) }
    expect(connection.select_all("SELECT * FROM events ORDER BY id").to_a).to eq(original_events)
    expect(connection.columns(:events).find { |column| column.name == "check_in_code" }.limit).to eq(8)
  end

  it "[A5T-25][Rainy day] accepts custom codes and refuses to truncate or discard them on rollback" do
    migration.suppress_messages { migration.migrate(:up) }
    connection.execute("UPDATE events SET check_in_code = 'MICROSOFT-2026' WHERE check_in_code IS NOT NULL")
    expect do
      migration.suppress_messages { migration.migrate(:down) }
    end.to raise_error(ActiveRecord::MigrationError, /Custom check-in codes cannot fit the old format/)
    expect(connection.select_value("SELECT check_in_code FROM events WHERE check_in_code IS NOT NULL")).to eq("MICROSOFT-2026")
    expect(connection.columns(:events).find { |column| column.name == "check_in_code" }.limit).to eq(32)
  end
end
