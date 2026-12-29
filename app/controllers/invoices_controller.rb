class InvoicesController < ApplicationController
  before_action :login_required
  before_action -> { require_entitlement!(:accountant_csv_export) }, only: :export
  before_action -> { require_entitlement!(:batch_invoicing) }, only: %i[batch_import create_batch_import]
  before_action -> { require_entitlement!(:credit_notes) }, only: :credit_note

  def index
    scope = current_store.invoices.includes(:order, :customer).recent
    @invoices, @pagination = paginate(scope)
  end

  def export
    invoices = current_store.invoices.authorized.includes(:fiscal_issuer, :associated_invoice).order(emitted_at: :asc, id: :asc)
    csv_data = build_accountant_csv(invoices)
    filename = "fidecard-comprobantes-#{Time.zone.today.strftime('%Y-%m')}.csv"

    send_data csv_data,
              filename: filename,
              type: "text/csv; charset=utf-8",
              disposition: "attachment"
  end

  def batch_import
  end

  def create_batch_import
    uploaded = params[:csv_file]
    csv_content = uploaded.respond_to?(:read) ? uploaded.read : params[:csv_text].to_s

    result = Fiscal::BatchInvoiceImporter.call(
      store: current_store,
      csv_content: csv_content,
      confirm_exclusion_risk: params[:confirm_exclusion_risk] == "1"
    )

    if result.created_count > 0 && result.errors.empty?
      redirect_to invoices_path, notice: "Se emitieron #{result.created_count} Facturas C desde el lote CSV."
    elsif result.created_count > 0
      redirect_to invoices_path, alert: "Se emitieron #{result.created_count} Facturas C, con errores: #{result.errors.first(3).join(' · ')}"
    else
      redirect_to batch_import_invoices_path, alert: result.errors.first || "No se pudo importar el CSV."
    end
  end

  def show
    @invoice = current_store.invoices.includes(:customer, :associated_invoice, :credit_notes, order: :order_items).find(params[:id])
    @store = current_store
  end

  def thermal
    @invoice = current_store.invoices.includes(:customer, :associated_invoice, :fiscal_issuer, order: :order_items).find(params[:id])
    @store = current_store
    @width = params[:width] == "80" ? "80mm" : "58mm"
    render layout: "thermal"
  end

  def create
    order = current_store.orders.includes(:order_items, :customer).find(params[:order_id])

    result = Fiscal::AuthorizeOrderInvoice.call(
      order,
      customer_doc_number: params[:customer_doc_number],
      customer_name: params[:customer_name],
      confirm_exclusion_risk: params[:confirm_exclusion_risk] == "1"
    )

    if result.ok
      notice = if result.already_existed
        "Esta venta ya cuenta con #{result.invoice.display_title} #{result.invoice.formatted_number}."
      else
        "#{result.invoice.display_title} #{result.invoice.formatted_number} emitida (CAE: #{result.invoice.cae})."
      end
      redirect_to invoice_path(result.invoice), notice: notice
    elsif result.redirect_to_billing
      redirect_to billing_path, alert: result.error
    else
      redirect_to order_path(order), alert: result.error
    end
  end

  def credit_note
    invoice = current_store.invoices.includes(:order, :customer, :credit_notes).find(params[:id])

    if invoice.credit_note? || !invoice.authorized?
      return redirect_to invoice_path(invoice), alert: "Solo se puede emitir Nota de Crédito sobre una factura autorizada."
    end

    if (existing = invoice.authorized_credit_note)
      return redirect_to invoice_path(existing), notice: "Esta factura ya cuenta con Nota de Crédito C #{existing.formatted_number}."
    end

    issuer = invoice.fiscal_issuer || current_store.primary_fiscal_issuer
    credit_note = Fiscal::GatewayFactory.for(issuer).authorize!(
      issuer: issuer,
      order: invoice.order,
      customer: invoice.customer,
      associated_invoice: invoice,
      invoice_type: "nota_credito_c",
      total_amount: invoice.total_amount.to_d,
      customer_doc_type: invoice.customer_doc_type,
      customer_doc_number: invoice.customer_doc_number,
      customer_name: invoice.customer_name
    )

    redirect_to invoice_path(credit_note), notice: "#{credit_note.display_title} #{credit_note.formatted_number} emitida (CAE: #{credit_note.cae})."
  rescue Fiscal::ArcaLiveGateway::Error => e
    redirect_to invoice_path(invoice), alert: e.message
  end

  private

  def resolve_buyer_details(order)
    customer = order.customer
    dni = params[:customer_doc_number].presence || customer&.document_number.presence
    name = params[:customer_name].presence || customer&.name.presence || "Consumidor Final"
    doc_type = dni.present? ? 96 : 99
    [ doc_type, dni, name ]
  end

  def build_accountant_csv(invoices)
    headers = %w[
      Fecha Tipo Codigo_ARCA Punto_de_Venta Numero CUIT_Emisor
      Cliente Doc_Tipo Doc_Numero Importe_Total Moneda CAE Vto_CAE
      Comprobante_Asociado Entorno
    ]

    rows = [ headers ]
    invoices.each do |inv|
      signed_amount = inv.credit_note? ? -inv.total_amount.to_d : inv.total_amount.to_d
      issuer_cuit = inv.fiscal_issuer&.cuit || current_store.cuit
      env = inv.raw_response.is_a?(Hash) ? inv.raw_response["environment"] : "mock"
      asoc = inv.associated_invoice&.formatted_number

      rows << [
        (inv.emitted_at || inv.created_at).strftime("%Y-%m-%d"),
        inv.display_title,
        inv.cbte_tipo,
        format("%04d", inv.punto_de_venta.to_i),
        inv.formatted_number,
        issuer_cuit,
        csv_safe(inv.customer_name),
        inv.doc_type_label,
        inv.customer_doc_number,
        format("%.2f", signed_amount),
        inv.currency,
        inv.cae,
        inv.cae_due_date&.strftime("%Y-%m-%d"),
        asoc,
        env
      ]
    end

    "\uFEFF" + rows.map { |row| row.map { |cell| csv_cell(cell) }.join(",") }.join("\r\n") + "\r\n"
  end

  def csv_safe(value)
    str = value.to_s
    str.match?(/\A[=+\-@\t\r]/) ? "'#{str}" : str
  end

  def csv_cell(value)
    str = value.to_s
    if str.include?(",") || str.include?("\"") || str.include?("\n") || str.include?("\r")
      "\"#{str.gsub('"', '""')}\""
    else
      str
    end
  end
end
