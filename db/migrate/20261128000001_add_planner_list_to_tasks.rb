class AddPlannerListToTasks < ActiveRecord::Migration[8.0]
  def change
    add_reference :tasks, :planner_list, foreign_key: true
    add_column :settings, :routines_copied_on, :date
  end
end
