class CreateOrderItemsAndStockMovements < ActiveRecord::Migration[8.1]
  def change
    create_table :order_items do |t|
      t.references :order, null: false, foreign_key: true
      t.references :product, null: true, foreign_key: true
      t.string :product_name, null: false
      t.string :ean
      t.integer :quantity, default: 1, null: false
      t.decimal :unit_price, precision: 10, scale: 2, null: false
      t.decimal :subtotal, precision: 10, scale: 2, null: false

      t.timestamps
    end

    create_table :stock_movements do |t|
      t.references :store, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.references :order, null: true, foreign_key: true
      t.references :user, null: true, foreign_key: true
      t.string :movement_type, null: false
      t.integer :quantity_delta, null: false
      t.integer :stock_after, null: false
      t.string :note

      t.timestamps
    end
    add_index :stock_movements, [ :store_id, :created_at ]

    add_column :orders, :stock_deducted_at, :datetime
    add_column :orders, :cash_received, :decimal, precision: 10, scale: 2
    add_column :orders, :cash_change, :decimal, precision: 10, scale: 2
  end
end
