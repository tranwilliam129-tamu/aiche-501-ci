class CreateSolidCacheEntries < ActiveRecord::Migration[8.1]
  def up
    unless table_exists?(:solid_cache_entries)
      create_table :solid_cache_entries do |t|
        t.binary :key, limit: 1024, null: false
        t.binary :value, limit: 536870912, null: false
        t.datetime :created_at, null: false
        t.integer :key_hash, limit: 8, null: false
        t.integer :byte_size, limit: 4, null: false
      end
    end

    # A manually installed table may already contain live rate-limit counters.
    # Validate it rather than replacing it or changing any stored values.
    validate_existing_columns!

    add_index :solid_cache_entries, :byte_size unless index_exists?(:solid_cache_entries, :byte_size)
    unless index_exists?(:solid_cache_entries, [ :key_hash, :byte_size ])
      add_index :solid_cache_entries, [ :key_hash, :byte_size ]
    end
    unless index_exists?(:solid_cache_entries, :key_hash, unique: true)
      add_index :solid_cache_entries, :key_hash, unique: true
    end
  end

  def down
    # This table may predate the migration and is needed by older releases too.
    raise ActiveRecord::IrreversibleMigration, "Keep solid_cache_entries and its data when rolling back application code."
  end

  private

  def validate_existing_columns!
    expected = {
      "id" => [ :integer, 8 ],
      "key" => [ :binary, nil ],
      "value" => [ :binary, nil ],
      "created_at" => [ :datetime, nil ],
      "key_hash" => [ :integer, 8 ],
      "byte_size" => [ :integer, 4 ]
    }
    columns = connection.columns(:solid_cache_entries).index_by(&:name)
    incompatible = expected.filter_map do |name, (type, limit)|
      column = columns[name]
      name unless column && column.type == type && !column.null && (limit.nil? || column.limit == limit)
    end
    incompatible << "primary key" unless connection.primary_key(:solid_cache_entries) == "id"

    if incompatible.any?
      raise ActiveRecord::MigrationError,
        "Existing solid_cache_entries has incompatible columns: #{incompatible.join(', ')}. Inspect it before migrating; no existing data was changed."
    end
  end
end
