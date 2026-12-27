# frozen_string_literal: true

class AddPrivacyComplianceTables < ActiveRecord::Migration[8.1]
  def change
    add_column :customers, :anonymized_at, :datetime
    add_column :users, :anonymized_at, :datetime

    create_table :privacy_audit_logs do |t|
      t.references :store, null: false, foreign_key: true
      t.string :subject_type, null: false
      t.integer :subject_id, null: false
      t.string :action, null: false
      t.string :requested_by, null: false
      t.text :retention_note
      t.datetime :created_at, null: false
    end

    add_index :privacy_audit_logs, [ :store_id, :subject_type, :subject_id ], name: "index_privacy_logs_on_store_and_subject"
  end
end
