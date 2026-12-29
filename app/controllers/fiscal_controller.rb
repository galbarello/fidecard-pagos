class FiscalController < ApplicationController
  before_action :login_required
  before_action :require_owner!

  MAX_CERT_BYTES = 64.kilobytes

  def index
    @store = current_store
    @issuer = current_store.primary_fiscal_issuer
    @monitor = current_entitlements.allows?(:monotributo_alerts) ? Fiscal::MonotributoMonitor.new(issuer: @issuer).call : nil
    @scales = Fiscal::MonotributoMonitor.scales
  end

  def update_settings
    if current_store.update(fiscal_settings_params)
      redirect_to fiscal_path, notice: "Configuración fiscal actualizada correctamente."
    else
      redirect_to fiscal_path, alert: current_store.errors.full_messages.to_sentence
    end
  end

  def generate_csr
    issuer = current_store.primary_fiscal_issuer
    csr_pem = Fiscal::CsrGenerator.generate!(issuer)
    send_data csr_pem,
              filename: "fidecard-#{issuer.cuit}.csr",
              type: "application/pkcs10",
              disposition: "attachment"
  rescue Fiscal::CsrGenerator::Error => e
    redirect_to fiscal_path, alert: e.message
  end

  def upload_certificate
    issuer = current_store.primary_fiscal_issuer
    pem = extract_certificate_pem
    cert = Fiscal::CsrGenerator.install_certificate!(issuer, pem)
    redirect_to fiscal_path, notice: "Certificado ARCA instalado correctamente (vence #{cert.not_after.strftime('%d/%m/%Y')})."
  rescue Fiscal::CsrGenerator::Error => e
    redirect_to fiscal_path, alert: e.message
  end

  def test_connection
    issuer = current_store.primary_fiscal_issuer
    unless issuer.live_arca?
      return redirect_to fiscal_path, notice: "Modo Simulación ARCA activo (sin conexión externa). Cambiá el entorno a Homologación o Producción para probar ARCA en vivo."
    end

    wsfe = Fiscal::WsfeClient.new
    dummy = wsfe.dummy(environment: issuer.arca_environment)
    unless dummy[:ok]
      return redirect_to fiscal_path, alert: "ARCA WSFEv1 respondió estado degradado (App=#{dummy[:app_server]}, DB=#{dummy[:db_server]}, Auth=#{dummy[:auth_server]})."
    end

    auth = Fiscal::WsaaClient.new.authenticate!(issuer: issuer)
    last_nro = wsfe.last_authorized_voucher(
      issuer: issuer,
      auth: auth,
      punto_de_venta: issuer.punto_de_venta,
      cbte_tipo: Invoice::INVOICE_TYPES["factura_c"]
    )
    redirect_to fiscal_path, notice: "Conexión ARCA (#{issuer.arca_environment}) exitosa · Última Factura C PV #{issuer.punto_de_venta}: N° #{last_nro}."
  rescue Fiscal::WsaaClient::Error, Fiscal::WsfeClient::Error => e
    redirect_to fiscal_path, alert: e.message
  end

  private

  def extract_certificate_pem
    if params[:certificate_file].respond_to?(:read)
      uploaded = params[:certificate_file]
      raise Fiscal::CsrGenerator::Error, "El archivo de certificado es demasiado grande." if uploaded.size > MAX_CERT_BYTES

      uploaded.read.to_s
    else
      params[:certificate_pem].to_s
    end
  end

  def fiscal_settings_params
    params.fetch(:store, {}).permit(
      :cuit, :tax_condition, :monotributo_category, :fiscal_activity_type,
      :punto_de_venta, :prior_12m_external_revenue,
      :monotributo_warn_pct, :monotributo_critical_pct, :arca_environment,
      :auto_invoice_on_approval
    )
  end
end
