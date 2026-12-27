# frozen_string_literal: true

require "securerandom"

module Privacy
  # Closes and anonymizes a merchant Store account and its Users under Ley 25.326,
  # while preserving statutory ARCA Invoices for the mandatory 10-year period
  # (Código Civil y Comercial Art. 328 / Ley 11.683).
  class CloseStoreAccount
    Result = Data.define(:ok, :already_closed, :retained_invoices_count, :error)

    RETENTION_NOTE = "Cuenta de comercio cerrada y usuarios anonimizados (Ley 25.326). " \
                     "Comprobantes fiscales ARCA conservados 10 años (CCyC Art. 328 / Ley 11.683)."

    def self.call(store, requested_by: "owner")
      new(store: store, requested_by: requested_by).call
    end

    def initialize(store:, requested_by: "owner")
      @store = store
      @requested_by = requested_by
    end

    def call
      if Demo::StoreSeeder.demo_store?(@store)
        return Result.new(ok: false, already_closed: false, retained_invoices_count: 0, error: "La cuenta Demo no puede cerrarse.")
      end

      @store.with_lock do
        retained_count = @store.invoices.count
        if @store.archived_at.present?
          return Result.new(ok: true, already_closed: true, retained_invoices_count: retained_count, error: nil)
        end

        @store.customers.where(anonymized_at: nil).find_each do |customer|
          Privacy::ForgetCustomer.call(customer, requested_by: @requested_by)
        end

        @store.users.where(anonymized_at: nil).find_each do |user|
          token = SecureRandom.hex(4)
          user.update!(
            username: "cerrado-#{user.id}-#{token}",
            email: "cerrado-#{user.id}-#{token}@anon.invalid",
            nombre: "Usuario Anonimizado",
            comercio: "Comercio Cerrado ##{@store.id}",
            password: SecureRandom.hex(24),
            anonymized_at: Time.current
          )
        end

        @store.update!(
          archived_at: Time.current,
          plan_status: "cancelled",
          transfer_alias: nil,
          transfer_cvu: nil,
          transfer_holder_name: nil
        )

        PrivacyAuditLog.create!(
          store: @store,
          subject_type: "Store",
          subject_id: @store.id,
          action: "anonymize",
          requested_by: @requested_by.to_s,
          retention_note: RETENTION_NOTE
        )

        Result.new(ok: true, already_closed: false, retained_invoices_count: retained_count, error: nil)
      end
    end
  end
end
