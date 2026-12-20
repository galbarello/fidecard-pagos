class AddStoresAndMultiTenancy < ActiveRecord::Migration[8.1]
  def up
    create_table :stores do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.string :currency, default: "ARS", null: false
      t.string :locale, default: "es-AR", null: false
      t.string :mercado_pago_pos_id
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :stores, :slug, unique: true

    add_reference :users, :store, foreign_key: true, null: true
    add_column :users, :role, :string, default: "owner", null: false

    add_reference :cards, :store, foreign_key: true, null: true

    add_reference :orders, :store, foreign_key: true, null: true
    add_reference :orders, :user, foreign_key: true, null: true

    backfill_existing_records!

    change_column_null :users, :store_id, false
    change_column_null :cards, :store_id, false
    change_column_null :orders, :store_id, false
  end

  def down
    remove_reference :orders, :user, foreign_key: true
    remove_reference :orders, :store, foreign_key: true
    remove_reference :cards, :store, foreign_key: true
    remove_column :users, :role
    remove_reference :users, :store, foreign_key: true
    drop_table :stores
  end

  private

  def backfill_existing_records!
    now = Time.current
    default_store_id = nil

    # Create a Store for each existing User based on their comercio name
    users = select_all("SELECT id, comercio, username FROM users")
    users.each do |u|
      store_name = u["comercio"].to_s.strip
      store_name = u["username"].to_s.strip if store_name.empty?
      store_name = "Comercio #{u['id']}" if store_name.empty?
      base_slug = store_name.parameterize.presence || "store-#{u['id']}"
      slug = "#{base_slug}-#{u['id']}"

      store_id = insert(
        "INSERT INTO stores (name, slug, currency, locale, active, created_at, updated_at) " \
        "VALUES (#{quote(store_name)}, #{quote(slug)}, 'ARS', 'es-AR', 1, #{quote(now)}, #{quote(now)})"
      )
      execute("UPDATE users SET store_id = #{store_id}, role = 'owner' WHERE id = #{u['id']}")
      default_store_id ||= store_id
    end

    # If cards or orders exist without any users, create a fallback default store
    has_orphans = select_value("SELECT COUNT(*) FROM cards WHERE store_id IS NULL").to_i > 0 ||
                  select_value("SELECT COUNT(*) FROM orders WHERE store_id IS NULL").to_i > 0

    if has_orphans && default_store_id.nil?
      default_store_id = insert(
        "INSERT INTO stores (name, slug, currency, locale, active, created_at, updated_at) " \
        "VALUES ('Fidecard Default', 'fidecard-default', 'ARS', 'es-AR', 1, #{quote(now)}, #{quote(now)})"
      )
    end

    if default_store_id
      execute("UPDATE cards SET store_id = #{default_store_id} WHERE store_id IS NULL")
      execute("UPDATE orders SET store_id = #{default_store_id} WHERE store_id IS NULL")
    end
  end
end
