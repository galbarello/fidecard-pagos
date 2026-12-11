class AddDescriptionToOrders < ActiveRecord::Migration[4.2]
  def self.up
    add_column :orders, :description, :string
  end

  def self.down
    remove_column :orders, :description
  end
end
