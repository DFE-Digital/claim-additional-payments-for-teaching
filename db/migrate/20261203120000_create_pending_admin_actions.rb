class CreatePendingAdminActions < ActiveRecord::Migration[8.0]
  def change
    create_table :pending_admin_actions, id: :uuid do |t|
      t.string :action_type, null: false
      t.string :title, null: false
      t.string :status, null: false, default: "pending"
      t.jsonb :payload, null: false, default: {}
      t.jsonb :proposed_changes, null: false, default: []
      t.uuid :resource_id
      t.references :requested_by, null: false, type: :uuid, foreign_key: {to_table: :dfe_sign_in_users}
      t.references :approved_by, type: :uuid, foreign_key: {to_table: :dfe_sign_in_users}
      t.datetime :approved_at
      t.datetime :expires_at
      t.timestamps
    end

    add_index :pending_admin_actions, [:status, :action_type]
    add_index :pending_admin_actions, [:status, :requested_by_id]
  end
end
