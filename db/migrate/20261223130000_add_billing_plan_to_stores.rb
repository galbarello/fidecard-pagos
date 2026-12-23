class AddBillingPlanToStores < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :plan_code, :string, null: false, default: "barrio"
    add_column :stores, :plan_status, :string, null: false, default: "active"
    add_column :stores, :trial_ends_at, :datetime
    add_column :stores, :plan_expires_at, :datetime
    add_column :stores, :plan_overrides, :text

    add_index :stores, :plan_code
  end
end
