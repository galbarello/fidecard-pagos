require "test_helper"
require "cgi"
require "openssl"

module Fiscal
  class ArcaLiveGatewayTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @store.update!(
        cuit: "20-30123456-3",
        punto_de_venta: 4,
        arca_environment: "homologacion",
        fiscal_activity_type: "goods"
      )
      @issuer = @store.primary_fiscal_issuer
      csr_pem = Fiscal::CsrGenerator.generate!(@issuer)
      install_self_signed_cert!(@issuer, csr_pem)
    end

    test "GatewayFactory dispatches mock vs live gateway by arca_environment" do
      assert_instance_of Fiscal::ArcaLiveGateway, Fiscal::GatewayFactory.for(@issuer)

      @issuer.update!(arca_environment: "mock")
      assert_instance_of Fiscal::ArcaMockGateway, Fiscal::GatewayFactory.for(@issuer)
    end

    test "WsaaClient signs PKCS#7 CMS, parses TA, and caches encrypted token across calls" do
      calls = 0
      stub_wsaa_post = lambda do |_url, body, soap_action:|
        calls += 1
        assert_includes body, "<wsaa:loginCms>"
        assert_equal "", soap_action
        wsaa_response_xml(token: "TOKEN_ABC", sign: "SIGN_XYZ", expires_at: 10.hours.from_now)
      end

      wsaa = Fiscal::WsaaClient.new(http_post: stub_wsaa_post)
      first_ta  = wsaa.authenticate!(issuer: @issuer)
      second_ta = wsaa.authenticate!(issuer: @issuer)

      assert_equal 1, calls, "Second call should reuse cached TA without hitting WSAA"
      assert_equal "TOKEN_ABC", first_ta[:token]
      assert_equal "SIGN_XYZ", second_ta[:sign]

      raw_token = FiscalIssuer.connection.select_value(
        "SELECT arca_ta_token FROM fiscal_issuers WHERE id = #{@issuer.id}"
      )
      assert_not_includes raw_token, "TOKEN_ABC", "Cached TA token must be encrypted in SQLite"
    end

    test "ArcaLiveGateway authorizes Factura C and linked Nota de Credito C via stubbed WSAA + WSFEv1" do
      wsaa = Fiscal::WsaaClient.new(http_post: lambda { |_url, _body, soap_action:|
        wsaa_response_xml(token: "LIVE_TOK", sign: "LIVE_SIG", expires_at: 10.hours.from_now)
      })

      captured_requests = []
      wsfe = Fiscal::WsfeClient.new(http_post: lambda { |_url, body, soap_action:|
        captured_requests << { soap_action: soap_action, body: body }
        if soap_action.end_with?("FECompUltimoAutorizado")
          last_voucher_xml(body.include?("<CbteTipo>13</CbteTipo>") ? 5 : 41)
        elsif soap_action.end_with?("FECAESolicitar")
          cae_response_xml(resultado: "A", cae: "76261221999999", cae_vto: "20261231")
        else
          dummy_response_xml
        end
      })

      gateway = Fiscal::ArcaLiveGateway.new(wsaa_client: wsaa, wsfe_client: wsfe)

      # 1. Factura C (last=41 -> next=42)
      factura = gateway.authorize!(issuer: @issuer, total_amount: 12_500.50, invoice_type: "factura_c")
      assert factura.authorized?
      assert_equal 42, factura.cbte_nro
      assert_equal "76261221999999", factura.cae
      assert_equal Date.new(2026, 12, 31), factura.cae_due_date
      assert_equal false, factura.raw_response["mock"]
      assert_equal "homologacion", factura.raw_response["environment"]

      # 2. Nota de Credito C (last=5 -> next=6, must include CbtesAsoc referencing Factura C #42)
      nc = gateway.authorize!(
        issuer: @issuer,
        total_amount: 12_500.50,
        invoice_type: "nota_credito_c",
        associated_invoice: factura
      )
      assert nc.credit_note?
      assert_equal 6, nc.cbte_nro
      assert_equal factura.id, nc.associated_invoice_id

      nc_soap = captured_requests.last[:body]
      assert_includes nc_soap, "<CbtesAsoc>"
      assert_includes nc_soap, "<Tipo>11</Tipo>"
      assert_includes nc_soap, "<Nro>42</Nro>"
    end

    test "ArcaLiveGateway raises clear Error when ARCA rejects a voucher" do
      wsaa = Fiscal::WsaaClient.new(http_post: lambda { |_url, _body, soap_action:|
        wsaa_response_xml(token: "TOK", sign: "SIG", expires_at: 10.hours.from_now)
      })
      wsfe = Fiscal::WsfeClient.new(http_post: lambda { |_url, _body, soap_action:|
        if soap_action.end_with?("FECompUltimoAutorizado")
          last_voucher_xml(0)
        else
          cae_response_xml(resultado: "R", cae: "", cae_vto: "", obs_code: "10016", obs_msg: "Fecha fuera de rango")
        end
      })

      gateway = Fiscal::ArcaLiveGateway.new(wsaa_client: wsaa, wsfe_client: wsfe)

      assert_no_difference("Invoice.count") do
        err = assert_raises(Fiscal::ArcaLiveGateway::Error) do
          gateway.authorize!(issuer: @issuer, total_amount: 100.00)
        end
        assert_includes err.message, "10016: Fecha fuera de rango"
      end
    end

    test "WsaaClient and ArcaLiveGateway never hold SQLite write locks or transactions during HTTP/SOAP I/O" do
      baseline_tx = FiscalIssuer.connection.open_transactions
      tx_depths_during_http = []

      wsaa = Fiscal::WsaaClient.new(http_post: lambda { |_url, _body, soap_action:|
        tx_depths_during_http << FiscalIssuer.connection.open_transactions
        wsaa_response_xml(token: "NOLOCK_TOK", sign: "NOLOCK_SIG", expires_at: 10.hours.from_now)
      })

      wsfe = Fiscal::WsfeClient.new(http_post: lambda { |_url, _body, soap_action:|
        tx_depths_during_http << FiscalIssuer.connection.open_transactions
        if soap_action.end_with?("FECompUltimoAutorizado")
          last_voucher_xml(9)
        else
          cae_response_xml(resultado: "A", cae: "76261223000001", cae_vto: "20270102")
        end
      })

      gateway = Fiscal::ArcaLiveGateway.new(wsaa_client: wsaa, wsfe_client: wsfe)
      invoice = gateway.authorize!(issuer: @issuer, total_amount: 2500.00)

      assert invoice.authorized?
      assert_equal 3, tx_depths_during_http.size
      assert_equal [ baseline_tx, baseline_tx, baseline_tx ], tx_depths_during_http
    end

    private

    def install_self_signed_cert!(issuer, csr_pem)
      csr = OpenSSL::X509::Request.new(csr_pem)
      key = OpenSSL::PKey::RSA.new(issuer.arca_private_key_pem)
      cert = OpenSSL::X509::Certificate.new
      cert.version = 2
      cert.serial = 1
      cert.subject = csr.subject
      cert.issuer = csr.subject
      cert.public_key = csr.public_key
      cert.not_before = Time.current - 1.minute
      cert.not_after = Time.current + 365.days
      cert.sign(key, OpenSSL::Digest::SHA256.new)
      Fiscal::CsrGenerator.install_certificate!(issuer, cert.to_pem)
    end

    def wsaa_response_xml(token:, sign:, expires_at:)
      inner = <<~XML
        <loginTicketResponse version="1.0">
          <header><expirationTime>#{expires_at.iso8601}</expirationTime></header>
          <credentials><token>#{token}</token><sign>#{sign}</sign></credentials>
        </loginTicketResponse>
      XML
      "<soapenv:Envelope xmlns:soapenv=\"http://schemas.xmlsoap.org/soap/envelope/\"><soapenv:Body><loginCmsResponse><loginCmsReturn>#{CGI.escapeHTML(inner)}</loginCmsReturn></loginCmsResponse></soapenv:Body></soapenv:Envelope>"
    end

    def last_voucher_xml(nro)
      "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\"><soap:Body><FECompUltimoAutorizadoResponse><FECompUltimoAutorizadoResult><CbteNro>#{nro}</CbteNro></FECompUltimoAutorizadoResult></FECompUltimoAutorizadoResponse></soap:Body></soap:Envelope>"
    end

    def cae_response_xml(resultado:, cae:, cae_vto:, obs_code: nil, obs_msg: nil)
      obs_xml = obs_code ? "<Observaciones><Obs><Code>#{obs_code}</Code><Msg>#{obs_msg}</Msg></Obs></Observaciones>" : ""
      <<~XML
        <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/">
          <soap:Body>
            <FECAESolicitarResponse>
              <FECAESolicitarResult>
                <FeDetResp>
                  <FECAEDetResponse>
                    <Resultado>#{resultado}</Resultado>
                    <CAE>#{cae}</CAE>
                    <CAEFchVto>#{cae_vto}</CAEFchVto>
                    #{obs_xml}
                  </FECAEDetResponse>
                </FeDetResp>
              </FECAESolicitarResult>
            </FECAESolicitarResponse>
          </soap:Body>
        </soap:Envelope>
      XML
    end

    def dummy_response_xml
      "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\"><soap:Body><FEDummyResponse><FEDummyResult><AppServer>OK</AppServer><DbServer>OK</DbServer><AuthServer>OK</AuthServer></FEDummyResult></FEDummyResponse></soap:Body></soap:Envelope>"
    end
  end
end
