class CreateLoyaltyRules < ActiveRecord::Migration[8.1]
  def change
    create_table :loyalty_rules do |t|
      t.references :store, null: false, foreign_key: true
      t.string :name, null: false
      t.string :trigger_type, null: false
      t.string :reward_type, null: false
      t.decimal :reward_value, precision: 10, scale: 2, null: false
      t.text :conditions
      t.integer :priority, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.datetime :starts_at
      t.datetime :ends_at
      t.timestamps
    end

    add_index :loyalty_rules, [ :store_id, :active, :priority ]
  end
end
