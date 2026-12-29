# frozen_string_literal: true

Yabeda.configure do
  counter :fidecard_orders_approved_total,
          tags: %i[payment_provider],
          comment: "Total approved POS orders by payment provider"

  counter :fidecard_orders_approved_ars_total,
          tags: %i[payment_provider],
          comment: "Total approved POS sales volume in ARS"

  counter :fidecard_invoices_authorized_total,
          tags: %i[invoice_type arca_environment],
          comment: "Total authorized ARCA invoices and credit notes"

  counter :fidecard_invoices_failed_total,
          tags: %i[arca_environment],
          comment: "Total failed ARCA invoice authorizations"
end
