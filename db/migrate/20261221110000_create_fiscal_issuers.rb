class CreateFiscalIssuers < ActiveRecord::Migration[8.1]
  def up
    create_table :fiscal_issuers do |t|
      t.references :store, null: false, foreign_key: true
      t.string :name, null: false
      t.string :cuit
      t.string :tax_condition, null: false, default: "monotributo"
      t.string :monotributo_category, null: false, default: "A"
      t.string :fiscal_activity_type, null: false, default: "goods"
      t.integer :punto_de_venta, null: false, default: 1
      t.decimal :prior_12m_external_revenue, precision: 14, scale: 2, null: false, default: 0
      t.integer :monotributo_warn_pct, null: false, default: 80
      t.integer :monotributo_critical_pct, null: false, default: 95
      t.string :arca_environment, null: false, default: "mock"
      t.boolean :active, null: false, default: true
      t.boolean :primary, null: false, default: false

      # Encrypted ARCA X.509 credentials & cached WSAA Ticket de Acceso
      t.text :arca_cert_pem
      t.text :arca_private_key_pem
      t.text :arca_ta_token
      t.text :arca_ta_sign
      t.datetime :arca_ta_expires_at
      t.datetime :arca_cert_expires_at

      t.timestamps
    end

    add_index :fiscal_issuers, [ :store_id, :cuit ], unique: true, where: "cuit IS NOT NULL"
    add_index :fiscal_issuers, [ :store_id, :primary ]

    add_reference :invoices, :fiscal_issuer, foreign_key: true

    # Backfill a primary FiscalIssuer for every existing Store and attach existing invoices
    say_with_time "Backfilling primary fiscal_issuers from stores" do
      now = Time.current.utc.iso8601
      select_all("SELECT id, name, cuit, tax_condition, monotributo_category, fiscal_activity_type, punto_de_venta, prior_12m_external_revenue, monotributo_warn_pct, monotributo_critical_pct, arca_environment FROM stores").each do |store|
        issuer_id = insert(
          "INSERT INTO fiscal_issuers (store_id, name, cuit, tax_condition, monotributo_category, fiscal_activity_type, punto_de_venta, prior_12m_external_revenue, monotributo_warn_pct, monotributo_critical_pct, arca_environment, active, \"primary\", created_at, updated_at) VALUES (" \
          "#{quote(store['id'])}, #{quote(store['name'])}, #{quote(store['cuit'])}, #{quote(store['tax_condition'])}, " \
          "#{quote(store['monotributo_category'])}, #{quote(store['fiscal_activity_type'])}, #{quote(store['punto_de_venta'])}, " \
          "#{quote(store['prior_12m_external_revenue'])}, #{quote(store['monotributo_warn_pct'])}, #{quote(store['monotributo_critical_pct'])}, " \
          "#{quote(store['arca_environment'])}, 1, 1, #{quote(now)}, #{quote(now)})"
        )
        execute("UPDATE invoices SET fiscal_issuer_id = #{quote(issuer_id)} WHERE store_id = #{quote(store['id'])} AND fiscal_issuer_id IS NULL")
      end
    end
  end

  def down
    remove_reference :invoices, :fiscal_issuer, foreign_key: true
    drop_table :fiscal_issuers
  end
end
