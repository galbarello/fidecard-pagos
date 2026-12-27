# frozen_string_literal: true

module Privacy
  # Exports all personal, loyalty, and statutory fiscal metadata held for a Customer
  # in compliance with Ley 25.326 Art. 14 (Derecho de Acceso).
  class ExportCustomerData
    def self.call(customer, requested_by: "merchant")
      new(customer: customer, requested_by: requested_by).call
    end

    def initialize(customer:, requested_by: "merchant")
      @customer = customer
      @requested_by = requested_by
    end

    def call
      store = @customer.store
      invoices = Invoice.where(store_id: store.id, customer_id: @customer.id).order(created_at: :desc)

      PrivacyAuditLog.create!(
        store: store,
        subject_type: "Customer",
        subject_id: @customer.id,
        action: "access_export",
        requested_by: @requested_by.to_s,
        retention_note: "Exportación ARCO Ley 25.326 Art. 14"
      )

      {
        exported_at: Time.current.iso8601,
        legal_basis: "Ley 25.326 Art. 14 (Derecho de Acceso)",
        store: { id: store.id, name: store.name, cuit: store.cuit },
        customer: {
          id: @customer.id,
          name: @customer.name,
          phone: @customer.phone,
          email: @customer.email,
          document_number: @customer.document_number,
          loyalty_code: @customer.loyalty_code,
          points_balance: @customer.points_balance,
          visits_count: @customer.visits_count,
          instagram_handle: @customer.instagram_handle,
          facebook_handle: @customer.facebook_handle,
          tiktok_handle: @customer.tiktok_handle,
          notes: @customer.notes,
          created_at: @customer.created_at.iso8601
        },
        loyalty_transactions: @customer.loyalty_transactions.recent.limit(100).map do |tx|
          {
            date: tx.created_at.iso8601,
            type: tx.transaction_type,
            points_delta: tx.points_delta,
            note: tx.note
          }
        end,
        fiscal_invoices_retained_10y: invoices.map do |inv|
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
