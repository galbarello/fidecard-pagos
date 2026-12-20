class AddStoreCreatedAtIndexToOrders < ActiveRecord::Migration[8.1]
  def change
    add_index :orders, [ :store_id, :created_at ], if_not_exists: true
  end
end
