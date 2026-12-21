module Fiscal
  # Offline ARCA (ex-AFIP) Mock Gateway for Factura C & Nota de Crédito C.
  # Generates sequential cbte_nro, realistic 14-digit CAE, and official ARCA QR with zero external calls.
  class ArcaMockGateway
    def authorize!(store: nil, issuer: nil, total_amount:, invoice_type: "factura_c", order: nil, customer: nil,
                   customer_doc_type: 99, customer_doc_number: nil, customer_name: nil, associated_invoice: nil)
      issuer ||= store.primary_fiscal_issuer
      store  ||= issuer.store
      cbte_tipo = Invoice::INVOICE_TYPES.fetch(invoice_type.to_s)
      pv = issuer.punto_de_venta.to_i

      issuer.with_lock do
        next_nro = store.invoices.where(punto_de_venta: pv, cbte_tipo: cbte_tipo).maximum(:cbte_nro).to_i + 1
        emitted_at = Time.current
        mock_cae = "76#{emitted_at.strftime('%y%m%d')}#{format('%06d', rand(100_000..999_999))}"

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
          cae: mock_cae,
          cae_due_date: (emitted_at + 10.days).to_date,
          emitted_at: emitted_at,
          raw_response: {
            "mock" => true,
            "environment" => issuer.arca_environment,
            "resultado" => "A",
            "cae" => mock_cae
          }
        )
      end
    end
  end
end
