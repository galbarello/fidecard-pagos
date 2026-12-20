class CreateInvoices < ActiveRecord::Migration[8.1]
  def change
    create_table :invoices do |t|
      t.references :store, null: false, foreign_key: true
      t.references :order, foreign_key: true
      t.references :customer, foreign_key: true
      t.references :associated_invoice, foreign_key: { to_table: :invoices }
      t.string :invoice_type, null: false, default: "factura_c"
      t.integer :cbte_tipo, null: false, default: 11
      t.integer :punto_de_venta, null: false
      t.integer :cbte_nro, null: false
      t.integer :customer_doc_type, null: false, default: 99
      t.string :customer_doc_number
      t.string :customer_name
      t.decimal :total_amount, precision: 12, scale: 2, null: false
      t.string :currency, null: false, default: "ARS"
      t.string :status, null: false, default: "pending"
      t.string :cae
      t.date :cae_due_date
      t.datetime :emitted_at
      t.string :public_token, null: false
      t.text :raw_response
      t.timestamps
    end

    add_index :invoices, [ :store_id, :punto_de_venta, :cbte_tipo, :cbte_nro ],
              unique: true, name: "index_invoices_on_store_pv_tipo_nro"
    add_index :invoices, :public_token, unique: true
    add_index :invoices, [ :store_id, :status, :emitted_at ]
  end
end
