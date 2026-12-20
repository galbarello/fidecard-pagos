class InvoicesController < ApplicationController
  before_action :login_required

  def index
    scope = current_store.invoices.includes(:order, :customer).recent
    @invoices, @pagination = paginate(scope)
  end

  def show
    @invoice = current_store.invoices.includes(:customer, order: :order_items).find(params[:id])
    @store = current_store
  end

  def create
    order = current_store.orders.includes(:order_items, :customer).find(params[:order_id])

    unless order.approved?
      return redirect_to order_path(order), alert: "Solo se pueden facturar ventas aprobadas."
    end

    if (existing = order.authorized_factura)
      return redirect_to invoice_path(existing), notice: "Esta venta ya cuenta con #{existing.display_title} #{existing.formatted_number}."
    end

    max_unit_price = order.order_items.map { |i| i.unit_price.to_d }.max || order.amount.to_d
    monitor = Fiscal::MonotributoMonitor.new(
      store: current_store,
      pending_amount: order.amount.to_d,
      max_item_unit_price: max_unit_price
    ).call

    if monitor.requires_confirmation && params[:confirm_exclusion_risk] != "1"
      return redirect_to order_path(order), alert: "Confirmá la casilla de advertencia de Monotributo antes de emitir esta factura."
    end

    doc_type, doc_number, doc_name = resolve_buyer_details(order)
    invoice = Fiscal::ArcaMockGateway.new.authorize!(
      store: current_store,
      order: order,
      customer: order.customer,
      invoice_type: "factura_c",
      total_amount: order.amount.to_d,
      customer_doc_type: doc_type,
      customer_doc_number: doc_number,
      customer_name: doc_name
    )

    redirect_to invoice_path(invoice), notice: "#{invoice.display_title} #{invoice.formatted_number} emitida (CAE: #{invoice.cae})."
  end

  private

  def resolve_buyer_details(order)
    customer = order.customer
    dni = params[:customer_doc_number].presence || customer&.document_number.presence
    name = params[:customer_name].presence || customer&.name.presence || "Consumidor Final"
    doc_type = dni.present? ? 96 : 99
    [ doc_type, dni, name ]
  end
end
