# frozen_string_literal: true

require "base64"

module ThermalHelper
  def rawbt_intent_url(plain_text)
    encoded = Base64.strict_encode64(plain_text.to_s.encode("UTF-8"))
    "rawbt:base64,#{encoded}"
  end

  def thermal_order_text(order, store)
    lines = []
    lines << (store&.name || "Fidecard Pagos").upcase
    lines << "COMANDA / TICKET ##{order.id}"
    lines << order.created_at.strftime("%d/%m/%Y %H:%M")
    lines << "Medio: #{order.payment_provider}"
    lines << ("-" * 32)

    if order.order_items.any?
      order.order_items.each do |item|
        lines << "#{item.quantity}x #{item.product_name}  $#{format('%.2f', item.subtotal.to_d)}"
      end
      lines << ("-" * 32)
    end

    if order.discount_amount.to_d > 0
      lines << "Descuento: -$#{format('%.2f', order.discount_amount.to_d)}"
    end
    lines << "TOTAL: $#{format('%.2f', order.amount.to_d)}"
    if order.cash? && order.cash_received.present?
      lines << "Recibido: $#{format('%.2f', order.cash_received.to_d)}"
      lines << "Vuelto:   $#{format('%.2f', order.cash_change.to_d)}"
    end
    lines << ("-" * 32)
    lines << "Documento no valido como factura"
    lines << "\n\n"
    lines.join("\n")
  end

  def thermal_invoice_text(invoice, store)
    lines = []
    lines << store.name.upcase
    lines << "CUIT: #{store.formatted_cuit || '20-00000000-0'}"
    lines << "#{invoice.display_title} (#{invoice.letter} COD. #{format('%03d', invoice.cbte_tipo)})"
    lines << "Nro: #{invoice.formatted_number}"
    lines << "Fecha: #{(invoice.emitted_at || invoice.created_at).strftime('%d/%m/%Y')}"
    lines << "Cliente: #{invoice.customer_name}"
    lines << ("-" * 32)

    if invoice.order&.order_items&.any?
      invoice.order.order_items.each do |item|
        lines << "#{item.quantity}x #{item.product_name}  $#{format('%.2f', item.subtotal.to_d)}"
      end
      lines << ("-" * 32)
    end

    lines << "TOTAL: $#{format('%.2f', invoice.total_amount.to_d)}"
    lines << "CAE: #{invoice.cae}"
    lines << "Vto CAE: #{invoice.cae_due_date&.strftime('%d/%m/%Y')}"
    lines << "\n\n"
    lines.join("\n")
  end
end
