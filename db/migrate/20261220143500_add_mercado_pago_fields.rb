class AddMercadoPagoFields < ActiveRecord::Migration[8.1]
  def up
    change_column :orders, :amount, :decimal, precision: 10, scale: 2

    add_column :orders, :payment_provider, :string, default: "paypal", null: false
    add_column :orders, :status, :string, default: "pending", null: false
    add_column :orders, :external_reference, :string
    add_column :orders, :external_order_id, :string
    add_column :orders, :qr_data, :text
    add_column :orders, :payer_email, :string
    add_column :orders, :payment_method_id, :string
    add_column :orders, :issuer_id, :string

    add_index :orders, :external_reference, unique: true
    add_index :orders, :external_order_id

    add_column :order_transactions, :provider, :string, default: "paypal", null: false
    add_column :order_transactions, :external_payment_id, :string
    add_column :order_transactions, :status, :string
    add_column :order_transactions, :status_detail, :string

    add_index :order_transactions, :external_payment_id
  end

  def down
    remove_index :order_transactions, :external_payment_id
    remove_column :order_transactions, :status_detail
    remove_column :order_transactions, :status
    remove_column :order_transactions, :external_payment_id
    remove_column :order_transactions, :provider

    remove_index :orders, :external_order_id
    remove_index :orders, :external_reference
    remove_column :orders, :issuer_id
    remove_column :orders, :payment_method_id
    remove_column :orders, :payer_email
    remove_column :orders, :qr_data
    remove_column :orders, :external_order_id
    remove_column :orders, :external_reference
    remove_column :orders, :status
    remove_column :orders, :payment_provider

    change_column :orders, :amount, :integer
  end
end
