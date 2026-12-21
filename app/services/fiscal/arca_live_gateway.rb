module Fiscal
  # Live ARCA (ex-AFIP) Electronic Invoicing Gateway using WSAA + WSFEv1.
  # Shares the exact authorize! signature as Fiscal::ArcaMockGateway.
  class ArcaLiveGateway
    class Error < StandardError; end

    def initialize(wsaa_client: WsaaClient.new, wsfe_client: WsfeClient.new)
      @wsaa_client = wsaa_client
      @wsfe_client = wsfe_client
    end

    def authorize!(store: nil, issuer: nil, total_amount:, invoice_type: "factura_c", order: nil, customer: nil,
                   customer_doc_type: 99, customer_doc_number: nil, customer_name: nil, associated_invoice: nil)
      issuer ||= store.primary_fiscal_issuer
      store  ||= issuer.store
      cbte_tipo = Invoice::INVOICE_TYPES.fetch(invoice_type.to_s)
      pv = issuer.punto_de_venta.to_i
      concept = issuer.fiscal_activity_type == "services" ? 2 : 1

      issuer.with_lock do
        auth = @wsaa_client.authenticate!(issuer: issuer)
        last_nro = @wsfe_client.last_authorized_voucher(
          issuer: issuer,
          auth: auth,
          punto_de_venta: pv,
          cbte_tipo: cbte_tipo
        )
        next_nro = last_nro + 1
        emitted_at = Time.current

        result = @wsfe_client.authorize_voucher(
          issuer: issuer,
          auth: auth,
          punto_de_venta: pv,
          cbte_tipo: cbte_tipo,
          cbte_nro: next_nro,
          concept: concept,
          doc_type: customer_doc_type.to_i,
          doc_number: customer_doc_number,
          total_amount: total_amount.to_d.round(2),
          emitted_on: emitted_at.to_date,
          associated_invoice: associated_invoice
        )

        store.invoices.create!(
          fiscal_issuer: issuer,
          order: order,
          customer: customer || order&.customer,
          associated_invoice: associated_invoice,
          invoice_type: invoice_type.to_s,
          cbte_tipo: cbte_tipo,
          punto_de_venta: pv,
          cbte_nro: next_nro,
          customer_doc_type: customer_doc_type.to_i,
          customer_doc_number: customer_doc_number.to_s.gsub(/\D/, "").presence,
          customer_name: customer_name.to_s.strip.presence || "Consumidor Final",
          total_amount: total_amount.to_d.round(2),
          currency: store.currency.presence || "ARS",
          status: "authorized",
          cae: result[:cae],
          cae_due_date: result[:cae_due_date],
          emitted_at: emitted_at,
          raw_response: {
            "mock" => false,
            "environment" => issuer.arca_environment,
            "resultado" => result[:resultado],
            "cae" => result[:cae],
            "observations" => result[:observations]
          }
        )
      end
    rescue WsaaClient::Error, WsfeClient::Error => e
      raise Error, e.message
    end
  end
end
