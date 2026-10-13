require "rails_helper"
require Rails.root.join("db/migrate/20261008000000_add_google_identity_to_members")

RSpec.describe "Google identity migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA google_identity_migration_spec")
        connection.schema_search_path = "google_identity_migration_spec"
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
      t.string :last_name
      t.string :major
      t.string :classification
      t.bigint :role_id, null: false
      t.timestamps
    end
    connection.add_index :members, :email, unique: true
    connection.create_table(:attendances) do |t|
      t.references :member, foreign_key: true
      t.bigint :event_id
      t.timestamps
    end
    connection.execute <<~SQL
      INSERT INTO members (id, email, first_name, last_name, major, classification, role_id, created_at, updated_at)
      VALUES (1, E' \\tLEGACY@EXAMPLE.COM\\n', 'Alex', 'Morgan', 'Chemistry', 'Junior', 7, '2026-09-01', '2026-09-02');
      INSERT INTO attendances (member_id, event_id, created_at, updated_at)
      VALUES (1, 10, '2026-09-10', '2026-09-10');
    SQL
  end

  def migrate(direction)
    migration = AddGoogleIdentityToMembers.new
    migration.suppress_messages { migration.migrate(direction) }
  end

  def rows(table)
    connection.select_all("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY id").to_a
  end

  it "[A5T-15][Sunny day] normalizes email while preserving profile data, roles, timestamps and attendance" do
    original_member = rows("members").sole
    original_attendance = rows("attendances")
    migrate(:up)
    person = rows("members").sole
    expect(person.except("google_uid", "google_name")).to eq(original_member.merge("email" => "legacy@example.com"))
    expect(person.values_at("google_uid", "google_name")).to eq([ nil, nil ])
    expect(rows("attendances")).to eq(original_attendance)

    migrate(:down)
    expect(rows("members").sole).to eq(original_member.merge("email" => "legacy@example.com"))
    expect(rows("attendances")).to eq(original_attendance)
  end

  it "[A5T-15][Rainy day] stops on normalized email collisions before changing any data" do
    connection.execute <<~SQL
      INSERT INTO members (id, email, role_id, created_at, updated_at)
      VALUES (2, 'legacy@example.com', 8, '2026-09-01', '2026-09-02')
    SQL
    original = rows("members")
    expect { migrate(:up) }.to raise_error(ActiveRecord::MigrationError, /member ID groups: 1, 2/)
    expect(rows("members")).to eq(original)
    expect(connection.column_exists?(:members, :google_uid)).to be(false)
  end

  it "[A5T-15][Sunny day] allows multiple unlinked profiles and keeps incomplete legacy records" do
    connection.execute <<~SQL
      INSERT INTO members (id, email, role_id, created_at, updated_at)
      VALUES (2, NULL, 8, '2026-09-01', '2026-09-02'), (3, NULL, 8, '2026-09-01', '2026-09-02')
    SQL
    migrate(:up)
    expect(rows("members").size).to eq(3)
    expect(rows("members").map { |row| row["google_uid"] }).to eq([ nil, nil, nil ])
  end
end
