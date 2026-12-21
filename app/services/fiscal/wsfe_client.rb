require "net/http"
require "nokogiri"
require "uri"

module Fiscal
  # SOAP client for ARCA (ex-AFIP) WSFEv1: FEDummy, FECompUltimoAutorizado, and FECAESolicitar.
  class WsfeClient
    class Error < StandardError; end

    ENDPOINTS = {
      "homologacion" => "https://wswhomo.afip.gov.ar/wsfev1/service.asmx",
      "produccion" => "https://servicios1.afip.gov.ar/wsfev1/service.asmx"
    }.freeze

    NAMESPACE = "http://ar.gov.afip.dif.FEV1/".freeze

    def initialize(http_post: nil)
      @http_post = http_post || method(:default_http_post)
    end

    def dummy(environment:)
      endpoint = endpoint_for(environment)
      envelope = wrap_soap("<FEDummy xmlns=\"#{NAMESPACE}\"/>")
      doc = parse_xml(@http_post.call(endpoint, envelope, soap_action: "#{NAMESPACE}FEDummy"))

      app  = text_at(doc, "AppServer")
      db   = text_at(doc, "DbServer")
      auth = text_at(doc, "AuthServer")
      { app_server: app, db_server: db, auth_server: auth, ok: (app == "OK" && db == "OK" && auth == "OK") }
    end

    def last_authorized_voucher(issuer:, auth:, punto_de_venta:, cbte_tipo:)
      endpoint = endpoint_for(issuer.arca_environment)
      body = <<~XML
        <FECompUltimoAutorizado xmlns="#{NAMESPACE}">
          #{auth_xml(auth, issuer.cuit)}
          <PtoVta>#{punto_de_venta.to_i}</PtoVta>
          <CbteTipo>#{cbte_tipo.to_i}</CbteTipo>
        </FECompUltimoAutorizado>
      XML

      doc = parse_xml(@http_post.call(endpoint, wrap_soap(body), soap_action: "#{NAMESPACE}FECompUltimoAutorizado"))
      check_errors!(doc)
      text_at(doc, "CbteNro").to_i
    end

    def authorize_voucher(issuer:, auth:, punto_de_venta:, cbte_tipo:, cbte_nro:, concept:, doc_type:, doc_number:, total_amount:, emitted_on: Date.current, associated_invoice: nil)
      endpoint = endpoint_for(issuer.arca_environment)
      fecha = emitted_on.strftime("%Y%m%d")
      amount_str = format("%.2f", total_amount.to_d)

      service_dates_xml = if concept.to_i != 1
        <<~XML
          <FchServDesde>#{fecha}</FchServDesde>
          <FchServHasta>#{fecha}</FchServHasta>
          <FchVtoPago>#{fecha}</FchVtoPago>
        XML
      else
        ""
      end

      asoc_xml = if associated_invoice.present?
        <<~XML
          <CbtesAsoc>
            <CbteAsoc>
              <Tipo>#{associated_invoice.cbte_tipo.to_i}</Tipo>
              <PtoVta>#{associated_invoice.punto_de_venta.to_i}</PtoVta>
              <Nro>#{associated_invoice.cbte_nro.to_i}</Nro>
              <Cuit>#{issuer.cuit.to_i}</Cuit>
              <CbteFch>#{(associated_invoice.emitted_at || associated_invoice.created_at).strftime('%Y%m%d')}</CbteFch>
            </CbteAsoc>
          </CbtesAsoc>
        XML
      else
        ""
      end

      body = <<~XML
        <FECAESolicitar xmlns="#{NAMESPACE}">
          #{auth_xml(auth, issuer.cuit)}
          <FeCAEReq>
            <FeCabReq>
              <CantReg>1</CantReg>
              <PtoVta>#{punto_de_venta.to_i}</PtoVta>
              <CbteTipo>#{cbte_tipo.to_i}</CbteTipo>
            </FeCabReq>
            <FeDetReq>
              <FECAEDetRequest>
                <Concepto>#{concept.to_i}</Concepto>
                <DocTipo>#{doc_type.to_i}</DocTipo>
                <DocNro>#{doc_number.to_s.gsub(/\D/, '').to_i}</DocNro>
                <CbteDesde>#{cbte_nro.to_i}</CbteDesde>
                <CbteHasta>#{cbte_nro.to_i}</CbteHasta>
                <CbteFch>#{fecha}</CbteFch>
                <ImpTotal>#{amount_str}</ImpTotal>
                <ImpTotConc>0.00</ImpTotConc>
                <ImpNeto>#{amount_str}</ImpNeto>
                <ImpOpEx>0.00</ImpOpEx>
                <ImpTrib>0.00</ImpTrib>
                <ImpIVA>0.00</ImpIVA>
                #{service_dates_xml}
                <MonId>PES</MonId>
                <MonCotiz>1</MonCotiz>
                #{asoc_xml}
              </FECAEDetRequest>
            </FeDetReq>
          </FeCAEReq>
        </FECAESolicitar>
      XML

      doc = parse_xml(@http_post.call(endpoint, wrap_soap(body), soap_action: "#{NAMESPACE}FECAESolicitar"))
      check_errors!(doc)

      resultado = text_at(doc, "Resultado")
      cae       = text_at(doc, "CAE")
      cae_vto   = text_at(doc, "CAEFchVto")
      obs       = collect_messages(doc, "Obs")

      if resultado != "A" || cae.blank?
        detail = obs.any? ? obs.join(" · ") : "Resultado=#{resultado}"
        raise Error, "ARCA rechazó el comprobante: #{detail}"
      end

      {
        resultado: resultado,
        cae: cae,
        cae_due_date: Date.strptime(cae_vto, "%Y%m%d"),
        observations: obs
      }
    end

    private

    def endpoint_for(environment)
      ENDPOINTS[environment] || raise(Error, "Entorno ARCA no soportado para WSFEv1: #{environment}")
    end

    def auth_xml(auth, cuit)
      <<~XML
        <Auth>
          <Token>#{auth[:token]}</Token>
          <Sign>#{auth[:sign]}</Sign>
          <Cuit>#{cuit.to_i}</Cuit>
        </Auth>
      XML
    end

    def wrap_soap(inner_xml)
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/">
          <soap:Body>
            #{inner_xml}
          </soap:Body>
        </soap:Envelope>
      XML
    end

    def parse_xml(xml_str)
      doc = Nokogiri::XML(xml_str.to_s) { |cfg| cfg.strict.nonet }
      fault = text_at(doc, "faultstring")
      raise Error, "Error SOAP ARCA WSFEv1: #{fault}" if fault.present?

      doc
    rescue Nokogiri::XML::SyntaxError => e
      raise Error, "XML inválido recibido desde WSFEv1: #{e.message}"
    end

    def check_errors!(doc)
      errs = collect_messages(doc, "Err")
      raise Error, "ARCA WSFEv1 error: #{errs.join(' · ')}" if errs.any?
    end

    def collect_messages(doc, node_name)
      doc.xpath("//*[local-name()='#{node_name}']").map do |node|
        code = node.at_xpath("./*[local-name()='Code']")&.text&.strip
        msg  = node.at_xpath("./*[local-name()='Msg']")&.text&.strip
        [ code, msg ].compact.join(": ")
      end.reject(&:blank?)
    end

    def text_at(doc, local_name)
      doc.at_xpath("//*[local-name()='#{local_name}']")&.text&.strip
    end

    def default_http_post(url, body, soap_action:)
      uri = URI.parse(url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 10
      http.read_timeout = 25

      req = Net::HTTP::Post.new(uri.request_uri)
      req["Content-Type"] = "text/xml; charset=utf-8"
      req["SOAPAction"] = "\"#{soap_action}\""
      req.body = body

      res = http.request(req)
      res.body.to_s
    rescue StandardError => e
      raise Error, "No se pudo conectar a ARCA WSFEv1: #{e.message}"
    end
  end
end
