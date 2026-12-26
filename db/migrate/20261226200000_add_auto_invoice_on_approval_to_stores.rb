# frozen_string_literal: true

class AddAutoInvoiceOnApprovalToStores < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :auto_invoice_on_approval, :boolean, default: false, null: false
  end
end
