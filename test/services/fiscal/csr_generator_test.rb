require "test_helper"
require "openssl"

module Fiscal
  class CsrGeneratorTest < ActionDispatch::IntegrationTest
    setup do
      @user = users(:foo)
      @store = stores(:foo_store)
      @store.update!(cuit: "20-30123456-3", punto_de_venta: 2)
    end

    test "generates valid ARCA PKCS#10 CSR via HTTP and installs matching X.509 certificate" do
      sign_in_as(@user)

      post fiscal_generate_csr_url
      assert_response :success
      assert_equal "application/pkcs10", response.media_type

      csr = OpenSSL::X509::Request.new(response.body)
      assert csr.verify(csr.public_key)
      subject_str = csr.subject.to_s
      assert_includes subject_str, "C=AR"
      assert_includes subject_str, "CN=fidecard_20301234563"
      assert_includes subject_str, "serialNumber=CUIT 20301234563"

      issuer = @store.primary_fiscal_issuer.reload
      assert issuer.arca_key_generated?
      assert_not issuer.arca_credentials_ready?

      # Self-sign the CSR as a simulated ARCA CA certificate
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

      patch fiscal_upload_certificate_url, params: { certificate_pem: cert.to_pem }
      assert_redirected_to fiscal_url

      issuer.reload
      assert issuer.arca_credentials_ready?
      assert_not_nil issuer.arca_cert_expires_at
    end

    test "rejects certificate that does not match generated private key" do
      issuer = @store.primary_fiscal_issuer
      Fiscal::CsrGenerator.generate!(issuer)

      other_key = OpenSSL::PKey::RSA.new(2048)
      other_cert = OpenSSL::X509::Certificate.new
      other_cert.version = 2
      other_cert.serial = 2
      other_cert.subject = OpenSSL::X509::Name.parse("/C=AR/CN=other")
      other_cert.issuer = other_cert.subject
      other_cert.public_key = other_key.public_key
      other_cert.not_before = Time.current - 1.minute
      other_cert.not_after = Time.current + 30.days
      other_cert.sign(other_key, OpenSSL::Digest::SHA256.new)

      err = assert_raises(Fiscal::CsrGenerator::Error) do
        Fiscal::CsrGenerator.install_certificate!(issuer, other_cert.to_pem)
      end
      assert_includes err.message, "no corresponde a la clave privada"
    end
  end
end
