class RmStriEmploymentBlobs < ActiveRecord::Migration[8.1]
  def change
    remove_column :targeted_retention_incentive_payments_eligibilities,
      :confirmed_employment_proof_blob_ids,
      :text,
      default: [],
      array: true
  end
end
