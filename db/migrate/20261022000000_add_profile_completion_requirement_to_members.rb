class AddProfileCompletionRequirementToMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :members, :profile_completion_required, :boolean, default: false, null: false
  end
end
