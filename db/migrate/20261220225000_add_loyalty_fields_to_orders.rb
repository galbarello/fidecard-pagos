class AddLoyaltyFieldsToOrders < ActiveRecord::Migration[8.1]
  def change
    add_reference :orders, :customer, foreign_key: true
    add_column :orders, :subtotal_amount, :decimal, precision: 10, scale: 2
    add_column :orders, :discount_amount, :decimal, precision: 10, scale: 2, null: false, default: 0
    add_column :orders, :points_redeemed, :integer, null: false, default: 0
    add_column :orders, :points_earned, :integer, null: false, default: 0
    add_column :orders, :loyalty_settled_at, :datetime
  end
end
