class CreateEventTypesAndLinkEvents < ActiveRecord::Migration[8.1]
  def up
    # An unknown legacy category needs a human decision, not an invented default.
    legacy_types = select_all("SELECT id, event_type FROM events ORDER BY id")
    missing_ids = legacy_types.select { |row| row["event_type"].to_s.strip.empty? }.map { |row| row["id"] }
    if missing_ids.any?
      raise ActiveRecord::MigrationError, "Assign an event type before migrating these event IDs: #{missing_ids.join(', ')}"
    end

    create_table :event_types do |t|
      t.string :name, null: false
      t.text :description
      t.timestamps
    end
    add_index :event_types, "lower(name)", unique: true, name: "index_event_types_on_lower_name"
    add_check_constraint :event_types, "name = btrim(name) AND name <> ''", name: "event_types_name_present_and_trimmed"

    add_reference :events, :event_type, foreign_key: true

    legacy_types.map { |row| row["event_type"] }.uniq.each do |legacy_name|
      name = connection.quote(legacy_name.strip)
      execute <<~SQL
        INSERT INTO event_types (name, created_at, updated_at)
        VALUES (#{name}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
        ON CONFLICT (lower(name)) DO NOTHING
      SQL
      execute <<~SQL
        UPDATE events
        SET event_type_id = (SELECT id FROM event_types WHERE lower(name) = lower(#{name}))
        WHERE event_type = #{connection.quote(legacy_name)}
      SQL
    end

    change_column_null :events, :event_type_id, false
    remove_column :events, :event_type, :string
  end

  def down
    add_column :events, :event_type, :string
    execute <<~SQL
      UPDATE events
      SET event_type = event_types.name
      FROM event_types
      WHERE events.event_type_id = event_types.id
    SQL
    remove_reference :events, :event_type, foreign_key: true
    drop_table :event_types
  end
end
