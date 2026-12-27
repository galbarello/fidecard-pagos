# frozen_string_literal: true

class AddArchivedAtToStores < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :archived_at, :datetime
  end
end
