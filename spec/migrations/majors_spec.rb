require "rails_helper"
require Rails.root.join("db/migrate/20261030000001_create_majors")

RSpec.describe "Major migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    original_path = connection.schema_search_path
    begin
      connection.transaction(requires_new: true) do
        connection.execute("CREATE SCHEMA major_migration_spec")
        connection.schema_search_path = "major_migration_spec"
        example.run
        raise ActiveRecord::Rollback
      end
    ensure
      connection.schema_search_path = original_path
      connection.schema_cache.clear!
    end
  end

  before do
    connection.create_table(:members) { |table| table.string :major }
    connection.execute <<~SQL
      INSERT INTO members (major)
      VALUES ('Old Major'), ('old major'), ('  Applied Physics  '), (NULL), ('  ')
    SQL
  end

  it "[A5T-31][Sunny day] creates defaults and backfills distinct legacy majors without changing member data" do
    migration = CreateMajors.new
    migration.suppress_messages { migration.migrate(:up) }

    majors = connection.select_values("SELECT name FROM majors")
    expect(majors).to include(*CreateMajors::DEFAULT_NAMES, "Old Major", "Applied Physics")
    expect(majors.count { |name| name.casecmp?("old major") }).to eq(1)
    expect(connection.select_values("SELECT major FROM members ORDER BY id").take(3))
      .to eq([ "Old Major", "old major", "  Applied Physics  " ])
  end
end
