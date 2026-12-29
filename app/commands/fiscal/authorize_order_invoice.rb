# frozen_string_literal: true

module Fiscal
  # Emits an ARCA Factura C for an approved Order, enforcing tenant entitlements,
  # Monotributo exclusion confirmation, and idempotency.
  class AuthorizeOrderInvoice
    Result = Data.define(:ok, :invoice, :already_existed, :error, :redirect_to_billing)

    def self.call(order, customer_doc_number: nil, customer_name: nil, confirm_exclusion_risk: false)
      new(
        order: order,
        customer_doc_number: customer_doc_number,
        customer_name: customer_name,
        confirm_exclusion_risk: confirm_exclusion_risk
      ).call
    end

    def initialize(order:, customer_doc_number: nil, customer_name: nil, confirm_exclusion_risk: false)
      @order = order
      @customer_doc_number = customer_doc_number
      @customer_name = customer_name
      @confirm_exclusion_risk = confirm_exclusion_risk
    end

    def call
      return fail_result("Solo se pueden facturar ventas aprobadas.") unless @order.approved?

      if (existing = @order.authorized_factura)
        return Result.new(ok: true, invoice: existing, already_existed: true, error: nil, redirect_to_billing: false)
      end

      store = @order.store
      entitlements = store.entitlements
      unless entitlements.can_emit_invoice?
        return fail_result(
          "Alcanzaste el límite de #{entitlements.monthly_invoices_limit} Facturas C mensuales del Plan Barrio. Pasate a Plan Comercio para facturación ilimitada.",
          redirect_to_billing: true
        )
      end

      issuer = store.primary_fiscal_issuer
      max_unit_price = @order.order_items.map { |i| i.unit_price.to_d }.max || @order.amount.to_d
      monitor = Fiscal::MonotributoMonitor.new(
        issuer: issuer,
        pending_amount: @order.amount.to_d,
        max_item_unit_price: max_unit_price
      ).call

      if monitor.requires_confirmation && !@confirm_exclusion_risk
        return fail_result("Confirmá la casilla de advertencia de Monotributo antes de emitir esta factura.")
      end

      doc_type, doc_number, doc_name = resolve_buyer_details
      invoice = Fiscal::GatewayFactory.for(issuer).authorize!(
        issuer: issuer,
        order: @order,
        customer: @order.customer,
        invoice_type: "factura_c",
        total_amount: @order.amount.to_d,
        customer_doc_type: doc_type,
        customer_doc_number: doc_number,
        customer_name: doc_name
      )
      Yabeda.fidecard_invoices_authorized_total.increment(
        { invoice_type: invoice.invoice_type, arca_environment: issuer.arca_environment }
      )

      Result.new(ok: true, invoice: invoice, already_existed: false, error: nil, redirect_to_billing: false)
    rescue Fiscal::ArcaLiveGateway::Error => e
      Yabeda.fidecard_invoices_failed_total.increment({ arca_environment: issuer&.arca_environment || "unknown" })
      fail_result(e.message)
    end

    private

    def resolve_buyer_details
      customer = @order.customer
      dni = @customer_doc_number.presence || customer&.document_number.presence
      name = @customer_name.presence || customer&.name.presence || "Consumidor Final"
      doc_type = dni.present? ? 96 : 99
      [ doc_type, dni, name ]
    end

    def fail_result(message, redirect_to_billing: false)
      Result.new(ok: false, invoice: nil, already_existed: false, error: message, redirect_to_billing: redirect_to_billing)
    end
  end
end
