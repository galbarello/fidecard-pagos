class AddComercioToUser < ActiveRecord::Migration[4.2]
  def self.up
    add_column :users, :comercio, :string
  end

  def self.down
    remove_column :users, :comercio
  end
end
