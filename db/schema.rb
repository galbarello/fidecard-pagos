# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_26_235800) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "customers", force: :cascade do |t|
    t.integer "store_id", null: false
    t.string "name", null: false
    t.string "phone", null: false
    t.string "document_number"
    t.string "email"
    t.string "instagram_handle"
    t.string "facebook_handle"
    t.string "tiktok_handle"
    t.string "loyalty_code", null: false
    t.integer "points_balance", default: 0, null: false
    t.integer "lifetime_points", default: 0, null: false
    t.integer "visits_count", default: 0, null: false
    t.datetime "last_visit_at"
    t.text "notes"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "anonymized_at"
    t.index ["loyalty_code"], name: "index_customers_on_loyalty_code", unique: true
    t.index ["store_id", "name"], name: "index_customers_on_store_id_and_name"
    t.index ["store_id", "phone"], name: "index_customers_on_store_id_and_phone", unique: true
    t.index ["store_id"], name: "index_customers_on_store_id"
  end

  create_table "fiscal_issuers", force: :cascade do |t|
    t.integer "store_id", null: false
    t.string "name", null: false
    t.string "cuit"
    t.string "tax_condition", default: "monotributo", null: false
    t.string "monotributo_category", default: "A", null: false
    t.string "fiscal_activity_type", default: "goods", null: false
    t.integer "punto_de_venta", default: 1, null: false
    t.decimal "prior_12m_external_revenue", precision: 14, scale: 2, default: "0.0", null: false
    t.integer "monotributo_warn_pct", default: 80, null: false
    t.integer "monotributo_critical_pct", default: 95, null: false
    t.string "arca_environment", default: "mock", null: false
    t.boolean "active", default: true, null: false
    t.boolean "primary", default: false, null: false
    t.text "arca_cert_pem"
    t.text "arca_private_key_pem"
    t.text "arca_ta_token"
    t.text "arca_ta_sign"
    t.datetime "arca_ta_expires_at"
    t.datetime "arca_cert_expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id", "cuit"], name: "index_fiscal_issuers_on_store_id_and_cuit", unique: true, where: "cuit IS NOT NULL"
    t.index ["store_id", "primary"], name: "index_fiscal_issuers_on_store_id_and_primary"
    t.index ["store_id"], name: "index_fiscal_issuers_on_store_id"
  end

  create_table "invoices", force: :cascade do |t|
    t.integer "store_id", null: false
    t.integer "order_id"
    t.integer "customer_id"
    t.integer "associated_invoice_id"
    t.string "invoice_type", default: "factura_c", null: false
    t.integer "cbte_tipo", default: 11, null: false
    t.integer "punto_de_venta", null: false
    t.integer "cbte_nro", null: false
    t.integer "customer_doc_type", default: 99, null: false
    t.string "customer_doc_number"
    t.string "customer_name"
    t.decimal "total_amount", precision: 12, scale: 2, null: false
    t.string "currency", default: "ARS", null: false
    t.string "status", default: "pending", null: false
    t.string "cae"
    t.date "cae_due_date"
    t.datetime "emitted_at"
    t.string "public_token", null: false
    t.text "raw_response"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "fiscal_issuer_id"
    t.index ["associated_invoice_id"], name: "index_invoices_on_associated_invoice_id"
    t.index ["customer_id"], name: "index_invoices_on_customer_id"
    t.index ["fiscal_issuer_id"], name: "index_invoices_on_fiscal_issuer_id"
    t.index ["order_id"], name: "index_invoices_on_order_id"
    t.index ["public_token"], name: "index_invoices_on_public_token", unique: true
    t.index ["store_id", "punto_de_venta", "cbte_tipo", "cbte_nro"], name: "index_invoices_on_store_pv_tipo_nro", unique: true
    t.index ["store_id", "status", "emitted_at"], name: "index_invoices_on_store_id_and_status_and_emitted_at"
    t.index ["store_id"], name: "index_invoices_on_store_id"
  end

  create_table "loyalty_rules", force: :cascade do |t|
    t.integer "store_id", null: false
    t.string "name", null: false
    t.string "trigger_type", null: false
    t.string "reward_type", null: false
    t.decimal "reward_value", precision: 10, scale: 2, null: false
    t.text "conditions"
    t.integer "priority", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id", "active", "priority"], name: "index_loyalty_rules_on_store_id_and_active_and_priority"
    t.index ["store_id"], name: "index_loyalty_rules_on_store_id"
  end

  create_table "loyalty_transactions", force: :cascade do |t|
    t.integer "store_id", null: false
    t.integer "customer_id", null: false
    t.integer "order_id"
    t.integer "user_id"
    t.string "transaction_type", null: false
    t.integer "points_delta", null: false
    t.integer "points_after", null: false
    t.decimal "discount_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.text "applied_rules"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "created_at"], name: "index_loyalty_transactions_on_customer_id_and_created_at"
    t.index ["customer_id"], name: "index_loyalty_transactions_on_customer_id"
    t.index ["order_id"], name: "index_loyalty_transactions_on_order_id"
    t.index ["store_id", "created_at"], name: "index_loyalty_transactions_on_store_id_and_created_at"
    t.index ["store_id"], name: "index_loyalty_transactions_on_store_id"
    t.index ["user_id"], name: "index_loyalty_transactions_on_user_id"
  end

  create_table "order_items", force: :cascade do |t|
    t.integer "order_id", null: false
    t.integer "product_id"
    t.string "product_name", null: false
    t.string "ean"
    t.integer "quantity", default: 1, null: false
    t.decimal "unit_price", precision: 10, scale: 2, null: false
    t.decimal "subtotal", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_order_items_on_order_id"
    t.index ["product_id"], name: "index_order_items_on_product_id"
  end

  create_table "order_transactions", force: :cascade do |t|
    t.integer "order_id"
    t.string "action"
    t.integer "amount"
    t.boolean "success"
    t.string "authorization"
    t.string "message"
    t.text "params"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "provider", default: "paypal", null: false
    t.string "external_payment_id"
    t.string "status"
    t.string "status_detail"
    t.index ["external_payment_id"], name: "index_order_transactions_on_external_payment_id"
  end

  create_table "orders", force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2
    t.string "ip_address"
    t.string "first_name"
    t.string "last_name"
    t.string "card_type"
    t.date "card_expires_on"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "finana"
    t.string "description"
    t.string "payment_provider", default: "paypal", null: false
    t.string "status", default: "pending", null: false
    t.string "external_reference"
    t.string "external_order_id"
    t.text "qr_data"
    t.string "payer_email"
    t.string "payment_method_id"
    t.string "issuer_id"
    t.integer "store_id", null: false
    t.integer "user_id"
    t.datetime "stock_deducted_at"
    t.decimal "cash_received", precision: 10, scale: 2
    t.decimal "cash_change", precision: 10, scale: 2
    t.string "public_token"
    t.datetime "expires_at"
    t.integer "customer_id"
    t.decimal "subtotal_amount", precision: 10, scale: 2
    t.decimal "discount_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "points_redeemed", default: 0, null: false
    t.integer "points_earned", default: 0, null: false
    t.datetime "loyalty_settled_at"
    t.index ["customer_id"], name: "index_orders_on_customer_id"
    t.index ["external_order_id"], name: "index_orders_on_external_order_id"
    t.index ["external_reference"], name: "index_orders_on_external_reference", unique: true
    t.index ["public_token"], name: "index_orders_on_public_token", unique: true
    t.index ["store_id", "created_at"], name: "index_orders_on_store_id_and_created_at"
    t.index ["store_id"], name: "index_orders_on_store_id"
    t.index ["user_id"], name: "index_orders_on_user_id"
  end

  create_table "privacy_audit_logs", force: :cascade do |t|
    t.integer "store_id", null: false
    t.string "subject_type", null: false
    t.integer "subject_id", null: false
    t.string "action", null: false
    t.string "requested_by", null: false
    t.text "retention_note"
    t.datetime "created_at", null: false
    t.index ["store_id", "subject_type", "subject_id"], name: "index_privacy_logs_on_store_and_subject"
    t.index ["store_id"], name: "index_privacy_audit_logs_on_store_id"
  end

  create_table "products", force: :cascade do |t|
    t.integer "store_id", null: false
    t.string "ean"
    t.string "name", null: false
    t.text "description"
    t.decimal "price", precision: 10, scale: 2, null: false
    t.decimal "cost_price", precision: 10, scale: 2
    t.integer "stock_quantity", default: 0, null: false
    t.integer "min_stock_threshold", default: 5, null: false
    t.string "category"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id", "ean"], name: "index_products_on_store_id_and_ean", unique: true, where: "ean IS NOT NULL AND ean != ''"
    t.index ["store_id", "name"], name: "index_products_on_store_id_and_name"
    t.index ["store_id"], name: "index_products_on_store_id"
  end

  create_table "stock_movements", force: :cascade do |t|
    t.integer "store_id", null: false
    t.integer "product_id", null: false
    t.integer "order_id"
    t.integer "user_id"
    t.string "movement_type", null: false
    t.integer "quantity_delta", null: false
    t.integer "stock_after", null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_stock_movements_on_order_id"
    t.index ["product_id"], name: "index_stock_movements_on_product_id"
    t.index ["store_id", "created_at"], name: "index_stock_movements_on_store_id_and_created_at"
    t.index ["store_id"], name: "index_stock_movements_on_store_id"
    t.index ["user_id"], name: "index_stock_movements_on_user_id"
  end

  create_table "stores", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "currency", default: "ARS", null: false
    t.string "locale", default: "es-AR", null: false
    t.string "mercado_pago_pos_id"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "transfer_alias"
    t.string "transfer_cvu"
    t.string "transfer_holder_name"
    t.boolean "loyalty_enabled", default: true, null: false
    t.decimal "loyalty_currency_unit", precision: 10, scale: 2, default: "100.0", null: false
    t.decimal "loyalty_point_value", precision: 10, scale: 2, default: "1.0", null: false
    t.integer "loyalty_max_discount_pct", default: 50, null: false
    t.string "cuit"
    t.string "tax_condition", default: "monotributo", null: false
    t.string "monotributo_category", default: "A", null: false
    t.string "fiscal_activity_type", default: "goods", null: false
    t.integer "punto_de_venta", default: 1, null: false
    t.decimal "prior_12m_external_revenue", precision: 12, scale: 2, default: "0.0", null: false
    t.integer "monotributo_warn_pct", default: 75, null: false
    t.integer "monotributo_critical_pct", default: 90, null: false
    t.string "arca_environment", default: "mock", null: false
    t.string "plan_code", default: "barrio", null: false
    t.string "plan_status", default: "active", null: false
    t.datetime "trial_ends_at"
    t.datetime "plan_expires_at"
    t.text "plan_overrides"
    t.boolean "auto_invoice_on_approval", default: false, null: false
    t.datetime "archived_at"
    t.index ["plan_code"], name: "index_stores_on_plan_code"
    t.index ["slug"], name: "index_stores_on_slug", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "username"
    t.string "email"
    t.string "password_hash"
    t.string "password_salt"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "comercio"
    t.string "nombre"
    t.integer "store_id", null: false
    t.string "role", default: "owner", null: false
    t.datetime "anonymized_at"
    t.index ["store_id"], name: "index_users_on_store_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "customers", "stores"
  add_foreign_key "fiscal_issuers", "stores"
  add_foreign_key "invoices", "customers"
  add_foreign_key "invoices", "fiscal_issuers"
  add_foreign_key "invoices", "invoices", column: "associated_invoice_id"
  add_foreign_key "invoices", "orders"
  add_foreign_key "invoices", "stores"
  add_foreign_key "loyalty_rules", "stores"
  add_foreign_key "loyalty_transactions", "customers"
  add_foreign_key "loyalty_transactions", "orders"
  add_foreign_key "loyalty_transactions", "stores"
  add_foreign_key "loyalty_transactions", "users"
  add_foreign_key "order_items", "orders"
  add_foreign_key "order_items", "products"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "stores"
  add_foreign_key "orders", "users"
  add_foreign_key "privacy_audit_logs", "stores"
  add_foreign_key "products", "stores"
  add_foreign_key "stock_movements", "orders"
  add_foreign_key "stock_movements", "products"
  add_foreign_key "stock_movements", "stores"
  add_foreign_key "stock_movements", "users"
  add_foreign_key "users", "stores"
end
