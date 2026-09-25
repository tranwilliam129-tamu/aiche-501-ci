class CreateMembers < ActiveRecord::Migration[8.0]
  def change
    create_table :members do |t|
      t.timestamps
    end
  end
end
