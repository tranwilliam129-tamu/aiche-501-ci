class AddGoogleIdentityToMembers < ActiveRecord::Migration[8.1]
  # Match Member's strip/downcase normalization, including ASCII whitespace.
  NORMALIZED_EMAIL = "lower(btrim(email, E' \\t\\n\\r\\f' || chr(11)))".freeze

  def up
    # Never merge people (and their roles/attendance) implicitly during migration.
    collisions = select_values(<<~SQL)
      SELECT string_agg(id::text, ', ' ORDER BY id)
      FROM members WHERE email IS NOT NULL
      GROUP BY #{NORMALIZED_EMAIL} HAVING COUNT(*) > 1
    SQL
    if collisions.any?
      raise ActiveRecord::MigrationError,
        "Resolve duplicate normalized emails for member ID groups: #{collisions.join('; ')} before migrating. No accounts were merged."
    end

    execute "UPDATE members SET email = #{NORMALIZED_EMAIL} WHERE email IS NOT NULL"
    # The existing unique email index plus this constraint also covers writes
    # that bypass Active Record normalization.
    add_check_constraint :members, "email = #{NORMALIZED_EMAIL}", name: "members_email_normalized"
    add_column :members, :google_uid, :string
    add_column :members, :google_name, :string
    add_index :members, :google_uid, unique: true
    add_check_constraint :members, "google_uid IS NULL OR (google_uid <> '' AND google_uid = btrim(google_uid))",
      name: "members_google_uid_present"
  end

  def down
    remove_check_constraint :members, name: "members_google_uid_present"
    remove_column :members, :google_uid
    remove_column :members, :google_name
    remove_check_constraint :members, name: "members_email_normalized"
    # Normalized emails, profiles, role assignments, and attendance are retained.
  end
end
