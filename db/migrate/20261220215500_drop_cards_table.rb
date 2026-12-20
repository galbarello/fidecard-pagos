class DropCardsTable < ActiveRecord::Migration[8.1]
  def change
    drop_table :cards, if_exists: true do |t|
      t.string :card_number, limit: 8
      t.string :first_name
      t.string :last_name
      t.date :card_expires_on
      t.references :store, foreign_key: true
      t.timestamps
    end
  end
end
