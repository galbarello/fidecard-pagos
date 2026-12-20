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

ActiveRecord::Schema[8.1].define(version: 2026_12_20_153600) do
  create_table "cards", force: :cascade do |t|
    t.string "card_number", limit: 8
    t.string "first_name"
    t.string "last_name"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.date "card_expires_on"
    t.integer "store_id", null: false
    t.index ["store_id"], name: "index_cards_on_store_id"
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
    t.index ["external_order_id"], name: "index_orders_on_external_order_id"
    t.index ["external_reference"], name: "index_orders_on_external_reference", unique: true
    t.index ["store_id"], name: "index_orders_on_store_id"
    t.index ["user_id"], name: "index_orders_on_user_id"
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
    t.index ["store_id"], name: "index_users_on_store_id"
  end

  add_foreign_key "cards", "stores"
  add_foreign_key "orders", "stores"
  add_foreign_key "orders", "users"
  add_foreign_key "users", "stores"
end
