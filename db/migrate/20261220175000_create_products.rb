class CreateProducts < ActiveRecord::Migration[8.1]
  def change
    create_table :products do |t|
      t.references :store, null: false, foreign_key: true
      t.string :ean
      t.string :name, null: false
      t.text :description
      t.decimal :price, precision: 10, scale: 2, null: false
      t.decimal :cost_price, precision: 10, scale: 2
      t.integer :stock_quantity, default: 0, null: false
      t.integer :min_stock_threshold, default: 5, null: false
      t.string :category
      t.boolean :active, default: true, null: false

      t.timestamps
    end

    add_index :products, [ :store_id, :ean ], unique: true, where: "ean IS NOT NULL AND ean != ''"
    add_index :products, [ :store_id, :name ]
  end
end
