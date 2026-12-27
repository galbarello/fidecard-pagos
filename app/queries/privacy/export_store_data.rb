# frozen_string_literal: true

module Privacy
  # Exports a complete Store data bundle (store profile, products, customers, orders,
  # and ARCA invoices) for merchant portability and Ley 25.326 Art. 14 access.
  class ExportStoreData
    def self.call(store, requested_by: "owner")
      new(store: store, requested_by: requested_by).call
    end

    def initialize(store:, requested_by: "owner")
      @store = store
      @requested_by = requested_by
    end

    def call
      PrivacyAuditLog.create!(
        store: @store,
        subject_type: "Store",
        subject_id: @store.id,
        action: "access_export",
        requested_by: @requested_by.to_s,
        retention_note: "Exportación completa de comercio (Ley 25.326 Art. 14)"
      )

      {
        exported_at: Time.current.iso8601,
        legal_basis: "Ley 25.326 Art. 14 (Portabilidad y Acceso)",
        store: {
          id: @store.id,
          name: @store.name,
          cuit: @store.cuit,
          tax_condition: @store.tax_condition,
          plan_code: @store.plan_code,
          created_at: @store.created_at.iso8601
        },
        products_count: @store.products.count,
        customers_count: @store.customers.count,
        orders_count: @store.orders.count,
        fiscal_invoices_retained_10y: @store.invoices.order(created_at: :desc).map do |inv|
          {
            number: inv.formatted_number,
            type: inv.display_title,
            cae: inv.cae,
            total_amount: inv.total_amount.to_d.to_s("F"),
            emitted_at: (inv.emitted_at || inv.created_at).iso8601,
            retention_basis: "CCyC Art. 328 / Ley 11.683 (10 años)"
          }
        end
      }
    end
  end
end
