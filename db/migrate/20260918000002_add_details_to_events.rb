class AddDetailsToEvents < ActiveRecord::Migration[8.0]
  def change
    add_column :events, :name, :string
    add_column :events, :date, :date
    add_column :events, :event_type, :string
    add_column :events, :location, :string
    add_column :events, :description, :text
  end
end
