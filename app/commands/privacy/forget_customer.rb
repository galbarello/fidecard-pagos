# frozen_string_literal: true

require "securerandom"

module Privacy
  # Implements Ley 25.326 Art. 16 Right to Be Forgotten (Supresión / Anonimización)
  # for a Customer: scrubs all non-fiscal PII and revokes /fidelidad/:code while
  # preserving statutory ARCA Invoice records for the mandatory 10-year period
  # (Código Civil y Comercial Art. 328 / Ley 11.683).
  class ForgetCustomer
    Result = Data.define(:ok, :already_anonymized, :retained_invoices_count, :audit_log)

    RETENTION_NOTE = "Datos personales y redes anonimizados (Ley 25.326 Art. 16). " \
                     "Comprobantes fiscales ARCA conservados por obligación legal de 10 años (CCyC Art. 328 / Ley 11.683)."

    def self.call(customer, requested_by: "customer")
      new(customer: customer, requested_by: requested_by).call
    end

    def initialize(customer:, requested_by: "customer")
      @customer = customer
      @requested_by = requested_by
    end

    def call
      @customer.with_lock do
        retained_count = Invoice.where(store_id: @customer.store_id, customer_id: @customer.id).count

        if @customer.anonymized_at.present?
          return Result.new(
            ok: true,
            already_anonymized: true,
            retained_invoices_count: retained_count,
            audit_log: nil
          )
        end

        @customer.update!(
          name: "Cliente Anonimizado",
          phone: "anon-#{@customer.id}-#{SecureRandom.hex(4)}",
          email: nil,
          document_number: nil,
          instagram_handle: nil,
          facebook_handle: nil,
          tiktok_handle: nil,
          notes: nil,
          active: false,
          anonymized_at: Time.current,
          loyalty_code: "ANON-#{SecureRandom.hex(6).upcase}"
        )

        Order.where(store_id: @customer.store_id, customer_id: @customer.id).update_all(payer_email: nil)
        @customer.loyalty_transactions.update_all(note: "Movimiento anonimizado (Ley 25.326)")

        audit_log = PrivacyAuditLog.create!(
          store: @customer.store,
          subject_type: "Customer",
          subject_id: @customer.id,
          action: "anonymize",
          requested_by: @requested_by.to_s,
          retention_note: RETENTION_NOTE
        )

        Result.new(
          ok: true,
          already_anonymized: false,
          retained_invoices_count: retained_count,
          audit_log: audit_log
        )
      end
    end
  end
end
