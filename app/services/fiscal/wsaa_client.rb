require "base64"
require "cgi"
require "net/http"
require "nokogiri"
require "openssl"
require "uri"

module Fiscal
  # Authenticates a FiscalIssuer against ARCA (ex-AFIP) WSAA using X.509 PKCS#7 CMS signing
  # and caches the ~12h Ticket de Acceso (TA) encrypted on the issuer record.
  class WsaaClient
    class Error < StandardError; end

    ENDPOINTS = {
      "homologacion" => "https://wsaahomo.afip.gov.ar/ws/services/LoginCms",
      "produccion" => "https://wsaa.afip.gov.ar/ws/services/LoginCms"
    }.freeze

    ISSUER_LOCKS_MUTEX = Mutex.new
    ISSUER_LOCKS = {}

    def initialize(http_post: nil)
      @http_post = http_post || method(:default_http_post)
    end

    def authenticate!(issuer:, service: "wsfe")
      raise Error, "Faltan credenciales ARCA (CUIT, clave privada o certificado .crt)." unless issuer.arca_credentials_ready?

      endpoint = ENDPOINTS[issuer.arca_environment]
      raise Error, "Entorno ARCA no soportado para WSAA: #{issuer.arca_environment}" unless endpoint

      if issuer.arca_ta_valid?
        return cached_ta(issuer)
      end

      # Serialize concurrent refreshes per issuer in memory without holding a SQLite write lock across HTTP I/O.
      mutex_for(issuer.id).synchronize do
        issuer.reload
        return cached_ta(issuer) if issuer.arca_ta_valid?

        tra_xml = build_tra(service: service)
        cms_b64 = sign_tra(tra_xml: tra_xml, cert_pem: issuer.arca_cert_pem, key_pem: issuer.arca_private_key_pem)
        soap_body = build_login_cms_envelope(cms_b64)
        response_xml = @http_post.call(endpoint, soap_body, soap_action: "")

        ta = parse_login_response(response_xml)

        issuer.with_lock do
          issuer.update!(
            arca_ta_token: ta[:token],
            arca_ta_sign: ta[:sign],
            arca_ta_expires_at: ta[:expires_at]
          )
        end
        ta
      end
    end

    def build_tra(service: "wsfe", now: Time.current)
      unique_id = now.to_i
      gen_time  = (now - 10.minutes).iso8601
      exp_time  = (now + 10.minutes).iso8601
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <loginTicketRequest version="1.0">
          <header>
            <uniqueId>#{unique_id}</uniqueId>
            <generationTime>#{gen_time}</generationTime>
            <expirationTime>#{exp_time}</expirationTime>
          </header>
          <service>#{service}</service>
        </loginTicketRequest>
      XML
    end

    def sign_tra(tra_xml:, cert_pem:, key_pem:)
      cert = OpenSSL::X509::Certificate.new(cert_pem)
      key  = OpenSSL::PKey::RSA.new(key_pem)
      pkcs7 = OpenSSL::PKCS7.sign(cert, key, tra_xml, [], OpenSSL::PKCS7::BINARY)
      Base64.strict_encode64(pkcs7.to_der)
    rescue OpenSSL::OpenSSLError => e
      raise Error, "Error firmando TRA con certificado ARCA: #{e.message}"
    end

    private

    def cached_ta(issuer)
      {
        token: issuer.arca_ta_token,
        sign: issuer.arca_ta_sign,
        expires_at: issuer.arca_ta_expires_at
      }
    end

    def mutex_for(issuer_id)
      ISSUER_LOCKS_MUTEX.synchronize { ISSUER_LOCKS[issuer_id] ||= Mutex.new }
    end

    def build_login_cms_envelope(cms_b64)
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" xmlns:wsaa="http://wsaa.view.sua.dvadac.desein.afip.gov">
          <soapenv:Header/>
          <soapenv:Body>
            <wsaa:loginCms>
              <wsaa:in0>#{cms_b64}</wsaa:in0>
            </wsaa:loginCms>
          </soapenv:Body>
        </soapenv:Envelope>
      XML
    end

    def parse_login_response(xml_str)
      doc = Nokogiri::XML(xml_str.to_s) { |cfg| cfg.strict.nonet }
      fault = doc.at_xpath("//*[local-name()='faultstring']")&.text&.strip
      raise Error, "ARCA WSAA rechazó la autenticación: #{fault}" if fault.present?

      encoded_return = doc.at_xpath("//*[local-name()='loginCmsReturn']")&.text
      raise Error, "Respuesta WSAA sin loginCmsReturn." if encoded_return.blank?

      inner_xml = CGI.unescapeHTML(encoded_return)
      ta_doc = Nokogiri::XML(inner_xml) { |cfg| cfg.strict.nonet }

      token = ta_doc.at_xpath("//token")&.text&.strip
      sign  = ta_doc.at_xpath("//sign")&.text&.strip
      exp   = ta_doc.at_xpath("//expirationTime")&.text&.strip

      raise Error, "Ticket de Acceso WSAA incompleto." if token.blank? || sign.blank?

      {
        token: token,
        sign: sign,
        expires_at: exp.present? ? Time.zone.parse(exp) : 12.hours.from_now
      }
    rescue Nokogiri::XML::SyntaxError => e
      raise Error, "XML inválido recibido desde WSAA: #{e.message}"
    end

    def default_http_post(url, body, soap_action:)
      uri = URI.parse(url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 10
      http.read_timeout = 20

      req = Net::HTTP::Post.new(uri.request_uri)
      req["Content-Type"] = "text/xml; charset=utf-8"
      req["SOAPAction"] = soap_action
      req.body = body

      res = http.request(req)
      res.body.to_s
    rescue StandardError => e
      raise Error, "No se pudo conectar a ARCA WSAA: #{e.message}"
    end
  end
end
