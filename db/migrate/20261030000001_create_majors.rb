class CreateMajors < ActiveRecord::Migration[8.1]
  DEFAULT_NAMES = [
    "Biomedical Engineering",
    "Chemical Engineering",
    "Chemistry",
    "Environmental Engineering",
    "Materials Science",
    "Mechanical Engineering"
  ].freeze

  def up
    create_table :majors do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :majors, "lower(name)", unique: true, name: "index_majors_on_lower_name"
    add_check_constraint :majors, "name = btrim(name) AND name <> ''", name: "majors_name_present_and_trimmed"

    DEFAULT_NAMES.each { |name| insert_major(name) }
    execute <<~SQL
      INSERT INTO majors (name, created_at, updated_at)
      SELECT DISTINCT btrim(major), CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM members
      WHERE major IS NOT NULL AND btrim(major) <> ''
      ON CONFLICT (lower(name)) DO NOTHING
    SQL
  end

  def down
    drop_table :majors
  end

  private

  def insert_major(name)
    quoted_name = connection.quote(name)
    execute <<~SQL
      INSERT INTO majors (name, created_at, updated_at)
      VALUES (#{quoted_name}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
      ON CONFLICT (lower(name)) DO NOTHING
    SQL
  end
end
