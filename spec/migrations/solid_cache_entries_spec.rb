require "rails_helper"
require Rails.root.join("db/migrate/20261030000000_create_solid_cache_entries")

RSpec.describe "Solid Cache migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migration) { CreateSolidCacheEntries.new }

  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA solid_cache_migration_spec")
        connection.schema_search_path = "solid_cache_migration_spec"
        example.run
        raise ActiveRecord::Rollback
      end
    ensure
      connection.schema_search_path = original_path
      connection.schema_cache.clear!
    end
  end

  def migrate
    migration.suppress_messages { migration.migrate(:up) }
  end

  # Reproduce a pre-existing manual installation independently of the migration.
  def create_manual_table(indexes: true)
    connection.execute <<~SQL
      CREATE TABLE solid_cache_entries (
        id bigserial PRIMARY KEY,
        key bytea NOT NULL,
        value bytea NOT NULL,
        created_at timestamp(6) NOT NULL,
        key_hash bigint NOT NULL,
        byte_size integer NOT NULL
      );
      INSERT INTO solid_cache_entries (key, value, created_at, key_hash, byte_size)
      VALUES ('existing-key', 'existing-value', '2026-10-29 12:00:00', 123, 26);
    SQL
    if indexes
      connection.execute <<~SQL
        CREATE INDEX index_solid_cache_entries_on_byte_size ON solid_cache_entries (byte_size);
        CREATE INDEX index_solid_cache_entries_on_key_hash_and_byte_size ON solid_cache_entries (key_hash, byte_size);
        CREATE UNIQUE INDEX index_solid_cache_entries_on_key_hash ON solid_cache_entries (key_hash);
      SQL
    end
  end

  def expect_cache_schema
    columns = connection.columns(:solid_cache_entries).index_by(&:name)
    expect(columns.keys).to match_array(%w[id key value created_at key_hash byte_size])
    expect(columns.values.map(&:null)).to all(eq(false))
    expect(columns.values_at("key", "value").map(&:type)).to eq([ :binary, :binary ])
    expect(columns.fetch("created_at").type).to eq(:datetime)
    expect(columns.values_at("id", "key_hash", "byte_size").map(&:limit)).to eq([ 8, 8, 4 ])
    expect(connection.primary_key(:solid_cache_entries)).to eq("id")
    indexes = connection.indexes(:solid_cache_entries)
    expect(indexes.map { |index| [ index.columns, index.unique ] }).to match_array([
      [ [ "byte_size" ], false ],
      [ [ "key_hash", "byte_size" ], false ],
      [ [ "key_hash" ], true ]
    ])
  end

  it "creates the cache schema without changing existing member, event, or attendance rows" do
    %w[members events attendances].each do |table|
      connection.create_table(table) { |t| t.string :existing_value }
      connection.execute("INSERT INTO #{table} (existing_value) VALUES ('Keep this record')")
    end
    original_rows = %w[members events attendances].to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{table}").to_a ]
    end

    migrate

    expect_cache_schema
    original_rows.each do |table, rows|
      expect(connection.select_all("SELECT * FROM #{table}").to_a).to eq(rows)
    end
  end

  it "accepts a manually created table and repeated runs without changing rows or indexes" do
    create_manual_table
    original_rows = connection.select_all("SELECT * FROM solid_cache_entries").to_a
    original_indexes = connection.indexes(:solid_cache_entries).map(&:name)

    2.times { migrate }

    expect_cache_schema
    expect(connection.select_all("SELECT * FROM solid_cache_entries").to_a).to eq(original_rows)
    expect(connection.indexes(:solid_cache_entries).map(&:name)).to match_array(original_indexes)
  end

  it "adds missing indexes without changing existing cache rows" do
    create_manual_table(indexes: false)
    original_rows = connection.select_all("SELECT * FROM solid_cache_entries").to_a

    migrate

    expect_cache_schema
    expect(connection.select_all("SELECT * FROM solid_cache_entries").to_a).to eq(original_rows)
  end

  it "stops on incompatible columns instead of replacing a pre-existing table" do
    connection.create_table(:solid_cache_entries) { |t| t.string :key }
    connection.execute("INSERT INTO solid_cache_entries (key) VALUES ('Keep this record')")
    original_rows = connection.select_all("SELECT * FROM solid_cache_entries").to_a

    expect { migrate }.to raise_error(ActiveRecord::MigrationError, /incompatible columns/)

    expect(connection.select_all("SELECT * FROM solid_cache_entries").to_a).to eq(original_rows)
    expect(connection.columns(:solid_cache_entries).map(&:name)).to eq(%w[id key])
    expect(connection.indexes(:solid_cache_entries)).to be_empty
  end

  it "refuses a destructive rollback, including for a manually created table" do
    create_manual_table
    original_rows = connection.select_all("SELECT * FROM solid_cache_entries").to_a
    migrate

    expect do
      migration.suppress_messages { migration.migrate(:down) }
    end.to raise_error(ActiveRecord::IrreversibleMigration, /Keep solid_cache_entries/)

    expect_cache_schema
    expect(connection.select_all("SELECT * FROM solid_cache_entries").to_a).to eq(original_rows)
  end
end
