class AddFiscalSettingsToStores < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :cuit, :string
    add_column :stores, :tax_condition, :string, null: false, default: "monotributo"
    add_column :stores, :monotributo_category, :string, null: false, default: "A"
    add_column :stores, :fiscal_activity_type, :string, null: false, default: "goods"
    add_column :stores, :punto_de_venta, :integer, null: false, default: 1
    add_column :stores, :prior_12m_external_revenue, :decimal, precision: 12, scale: 2, null: false, default: 0
    add_column :stores, :monotributo_warn_pct, :integer, null: false, default: 75
    add_column :stores, :monotributo_critical_pct, :integer, null: false, default: 90
    add_column :stores, :arca_environment, :string, null: false, default: "mock"
  end
end
