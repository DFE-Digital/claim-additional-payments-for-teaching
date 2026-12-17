class AddCensusSubjectsTaughtCheckThresholdToJourneyConfigurations < ActiveRecord::Migration[8.1]
  def change
    add_column :journey_configurations,
      :census_subjects_taught_check_threshold,
      :integer,
      default: 5,
      null: false
  end
end
