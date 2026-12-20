class AddPublicCheckoutFieldsToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :public_token, :string
    add_column :orders, :expires_at, :datetime
    add_index :orders, :public_token, unique: true
  end
end
