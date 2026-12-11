class AddNombreUsuarioToUser < ActiveRecord::Migration[4.2]
  def self.up
    add_column :users, :nombre, :string
  end

  def self.down
    remove_column :users, :nombre
  end
end
