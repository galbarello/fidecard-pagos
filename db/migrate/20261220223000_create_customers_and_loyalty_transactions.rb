class CreateCustomersAndLoyaltyTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :customers do |t|
      t.references :store, null: false, foreign_key: true
      t.string :name, null: false
      t.string :phone, null: false
      t.string :document_number
      t.string :email
      t.string :instagram_handle
      t.string :facebook_handle
      t.string :tiktok_handle
      t.string :loyalty_code, null: false
      t.integer :points_balance, null: false, default: 0
      t.integer :lifetime_points, null: false, default: 0
      t.integer :visits_count, null: false, default: 0
      t.datetime :last_visit_at
      t.text :notes
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    add_index :customers, [ :store_id, :phone ], unique: true
    add_index :customers, :loyalty_code, unique: true
    add_index :customers, [ :store_id, :name ]

    create_table :loyalty_transactions do |t|
      t.references :store, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      t.references :order, foreign_key: true
      t.references :user, foreign_key: true
      t.string :transaction_type, null: false
      t.integer :points_delta, null: false
      t.integer :points_after, null: false
      t.decimal :discount_amount, precision: 10, scale: 2, null: false, default: 0
      t.text :applied_rules
      t.string :note
      t.timestamps
    end

    add_index :loyalty_transactions, [ :store_id, :created_at ]
    add_index :loyalty_transactions, [ :customer_id, :created_at ]

    add_column :stores, :loyalty_enabled, :boolean, null: false, default: true
    add_column :stores, :loyalty_currency_unit, :decimal, precision: 10, scale: 2, null: false, default: 100.0
    add_column :stores, :loyalty_point_value, :decimal, precision: 10, scale: 2, null: false, default: 1.0
    add_column :stores, :loyalty_max_discount_pct, :integer, null: false, default: 50
  end
end
