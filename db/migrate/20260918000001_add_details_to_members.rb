class AddDetailsToMembers < ActiveRecord::Migration[8.0]
  def change
    add_column :members, :first_name, :string
    add_column :members, :last_name, :string
    add_column :members, :email, :string
    add_column :members, :major, :string
    add_column :members, :classification, :string

    add_index :members, :email, unique: true
  end
end
