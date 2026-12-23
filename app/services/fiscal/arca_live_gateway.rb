module Fiscal
  # Live ARCA (ex-AFIP) Electronic Invoicing Gateway using WSAA + WSFEv1.
  # Shares the exact authorize! signature as Fiscal::ArcaMockGateway.
  class ArcaLiveGateway
    class Error < StandardError; end

    VOUCHER_LOCKS_MUTEX = Mutex.new
    VOUCHER_LOCKS = {}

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

      # Serialize voucher numbering per (issuer, PV, CbteTipo) in memory so SQLite write locks
      # are never held open during 20-25s ARCA WSAA/WSFEv1 SOAP network calls.
      result, next_nro, emitted_at = voucher_mutex_for(issuer.id, pv, cbte_tipo).synchronize do
        auth = @wsaa_client.authenticate!(issuer: issuer)
        last_nro = @wsfe_client.last_authorized_voucher(
          issuer: issuer,
          auth: auth,
          punto_de_venta: pv,
          cbte_tipo: cbte_tipo
        )
        candidate_nro = last_nro + 1
        now = Time.current

        soap_result = @wsfe_client.authorize_voucher(
          issuer: issuer,
          auth: auth,
          punto_de_venta: pv,
          cbte_tipo: cbte_tipo,
          cbte_nro: candidate_nro,
          concept: concept,
          doc_type: customer_doc_type.to_i,
          doc_number: customer_doc_number,
          total_amount: total_amount.to_d.round(2),
          emitted_on: now.to_date,
          associated_invoice: associated_invoice
        )

        [ soap_result, candidate_nro, now ]
      end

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
    rescue WsaaClient::Error, WsfeClient::Error => e
      raise Error, e.message
    end

    private

    def voucher_mutex_for(issuer_id, pv, cbte_tipo)
      key = "#{issuer_id}:#{pv}:#{cbte_tipo}"
      VOUCHER_LOCKS_MUTEX.synchronize { VOUCHER_LOCKS[key] ||= Mutex.new }
    end
  end
end
