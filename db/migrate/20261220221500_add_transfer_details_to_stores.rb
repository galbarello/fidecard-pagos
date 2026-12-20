class AddTransferDetailsToStores < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :transfer_alias, :string
    add_column :stores, :transfer_cvu, :string
    add_column :stores, :transfer_holder_name, :string
  end
end
