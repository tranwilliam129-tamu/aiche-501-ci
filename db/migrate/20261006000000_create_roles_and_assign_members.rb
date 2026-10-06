class CreateRolesAndAssignMembers < ActiveRecord::Migration[8.1]
  def up
    create_table :roles do |t|
      t.string :name, null: false
      t.text :description
      t.timestamps
    end
    add_index :roles, "lower(name)", unique: true, name: "index_roles_on_lower_name"
    add_check_constraint :roles, "name = btrim(name) AND name <> ''", name: "roles_name_present_and_trimmed"

    %w[student member officer president].each do |name|
      execute <<~SQL
        INSERT INTO roles (name, created_at, updated_at)
        VALUES (#{connection.quote(name)}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
      SQL
    end

    add_reference :members, :role, foreign_key: true
    execute "UPDATE members SET role_id = (SELECT id FROM roles WHERE name = 'member')"
    change_column_null :members, :role_id, false
  end

  def down
    remove_reference :members, :role, foreign_key: true
    drop_table :roles
  end
end
