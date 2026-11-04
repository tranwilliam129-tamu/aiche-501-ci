require "rails_helper"
require Rails.root.join("db/migrate/20261029000000_add_check_in_code_to_events")

RSpec.describe "Event check-in code migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA check_in_code_migration_spec")
        connection.schema_search_path = "check_in_code_migration_spec"
        example.run
        raise ActiveRecord::Rollback
      end
    ensure
      connection.schema_search_path = original_path
      connection.schema_cache.clear!
    end
  end

  it "[A5T-25][Sunny day] preserves existing event details and attendance through migration and rollback" do
    connection.create_table(:events) do |t|
      t.string :name
      t.date :date
      t.string :status
      t.timestamps
    end
    connection.create_table(:attendances) do |t|
      t.references :event, foreign_key: true
      t.bigint :member_id
      t.timestamps
    end
    connection.execute <<~SQL
      INSERT INTO events (id, name, date, status, created_at, updated_at)
      VALUES (1, 'Existing event', '2026-10-01', 'finished', '2026-09-01', '2026-09-02');
      INSERT INTO attendances (event_id, member_id, created_at, updated_at)
      VALUES (1, 10, '2026-10-01', '2026-10-01');
    SQL
    original_event = connection.select_all("SELECT * FROM events").sole
    original_attendance = connection.select_all("SELECT * FROM attendances").to_a
    migration = AddCheckInCodeToEvents.new
    migration.suppress_messages { migration.migrate(:up) }

    expect(connection.select_all("SELECT * FROM events").sole).to eq(original_event.merge("check_in_code" => nil))
    expect(connection.select_all("SELECT * FROM attendances").to_a).to eq(original_attendance)

    connection.execute("UPDATE events SET check_in_code = 'ABCD2345'")
    migration.suppress_messages { migration.migrate(:down) }
    expect(connection.select_all("SELECT * FROM events").sole).to eq(original_event)
    expect(connection.select_all("SELECT * FROM attendances").to_a).to eq(original_attendance)
  end
end
