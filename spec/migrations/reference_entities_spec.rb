require "rails_helper"
require Rails.root.join("db/migrate/20261006000000_create_roles_and_assign_members")
require Rails.root.join("db/migrate/20261006000001_create_event_types_and_link_events")

RSpec.describe "Reference entity migrations", type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  # Exercise the real migrations against a legacy schema without touching app data.
  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA entity_migration_spec")
        connection.schema_search_path = "entity_migration_spec"
        example.run
        raise ActiveRecord::Rollback
      end
    ensure
      connection.schema_search_path = original_path
      connection.schema_cache.clear!
    end
  end

  before do
    connection.create_table(:members) do |t|
      t.string :email
      t.string :first_name
      t.timestamps
    end
    connection.create_table(:events) do |t|
      t.string :name
      t.string :event_type
      t.string :status, null: false, default: "open"
      t.date :date
      t.timestamps
    end
    connection.create_table(:attendances) do |t|
      t.references :member, null: false, foreign_key: true
      t.references :event, null: false, foreign_key: true
      t.timestamps
    end
    connection.execute <<~SQL
      INSERT INTO members (id, email, first_name, created_at, updated_at)
      VALUES (1, 'legacy@example.com', 'Alex', '2026-09-01', '2026-09-02');
      INSERT INTO events (id, name, event_type, status, date, created_at, updated_at)
      VALUES (1, 'Welcome', ' Meeting ', 'finished', '2026-09-10', '2026-09-01', '2026-09-02'),
             (2, 'Next meeting', 'meeting', 'open', '2026-10-10', '2026-09-01', '2026-09-02'),
             (3, 'Guest speaker', 'Speaker''s Visit', 'rescheduled', '2026-10-12', '2026-09-01', '2026-09-02');
      INSERT INTO attendances (member_id, event_id, created_at, updated_at)
      VALUES (1, 1, '2026-09-10', '2026-09-10');
    SQL
  end

  def migrate(migration_class, direction)
    migration = migration_class.new
    migration.suppress_messages { migration.migrate(direction) }
  end

  def rows(table)
    connection.select_all("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY id").to_a
  end

  it "backfills roles and categories while preserving people, events, timestamps, and attendance" do
    original_members = rows("members")
    original_events = rows("events")
    original_attendances = rows("attendances")

    migrate(CreateRolesAndAssignMembers, :up)
    migrate(CreateEventTypesAndLinkEvents, :up)

    expect(rows("roles").map { |row| row["name"] }).to match_array(%w[student member officer president])
    member_role_id = connection.select_value("SELECT id FROM roles WHERE name = 'member'")
    expect(rows("members").map { |row| row["role_id"] }).to eq([ member_role_id ])
    expect(rows("members").map { |row| row.except("role_id") }).to eq(original_members)
    expect(rows("events").map { |row| row.except("event_type_id") }).to eq(original_events.map { |row| row.except("event_type") })
    expect(rows("attendances")).to eq(original_attendances)
    expect(rows("event_types").map { |row| row["name"] }).to eq([ "Meeting", "Speaker's Visit" ])
    expect(rows("events")[0]["event_type_id"]).to eq(rows("events")[1]["event_type_id"])
    expect(connection.columns(:members).find { |column| column.name == "role_id" }.null).to be(false)
    expect(connection.columns(:events).find { |column| column.name == "event_type_id" }.null).to be(false)
    expect(connection.column_exists?(:events, :event_type)).to be(false)
  end

  it "restores category text and keeps attendance when rolling back" do
    original_attendances = rows("attendances")
    migrate(CreateRolesAndAssignMembers, :up)
    migrate(CreateEventTypesAndLinkEvents, :up)
    migrate(CreateEventTypesAndLinkEvents, :down)
    migrate(CreateRolesAndAssignMembers, :down)

    expect(rows("events").map { |row| row["event_type"] }).to eq([ "Meeting", "Meeting", "Speaker's Visit" ])
    expect(rows("attendances")).to eq(original_attendances)
    expect(connection.table_exists?(:roles)).to be(false)
    expect(connection.table_exists?(:event_types)).to be(false)
    expect(connection.column_exists?(:members, :role_id)).to be(false)
  end

  [ nil, " \t " ].each do |value|
    it "stops without changing data when a legacy category is #{value.inspect}" do
      connection.execute("UPDATE events SET event_type = #{connection.quote(value)} WHERE id = 1")
      original_events = rows("events")

      expect { migrate(CreateEventTypesAndLinkEvents, :up) }
        .to raise_error(ActiveRecord::MigrationError, /event IDs: 1/)

      expect(rows("events")).to eq(original_events)
      expect(connection.table_exists?(:event_types)).to be(false)
      expect(connection.column_exists?(:events, :event_type_id)).to be(false)
    end
  end

  it "can migrate a database without people or events" do
    connection.execute("DELETE FROM attendances; DELETE FROM events; DELETE FROM members")
    migrate(CreateRolesAndAssignMembers, :up)
    migrate(CreateEventTypesAndLinkEvents, :up)

    expect(rows("roles").size).to eq(4)
    expect(rows("event_types")).to be_empty
    expect(rows("members")).to be_empty
    expect(rows("events")).to be_empty
  end
end
