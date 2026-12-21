require "openssl"

module Fiscal
  # Generates RSA-2048 private keys + ARCA-compliant PKCS#10 CSRs (zero CLI required)
  # and validates uploaded X.509 certificates against the stored encrypted private key.
  class CsrGenerator
    class Error < StandardError; end

    def self.generate!(issuer)
      raise Error, "Configurá y guardá un CUIT válido antes de generar la solicitud CSR." unless issuer.cuit.present?

      key = OpenSSL::PKey::RSA.new(2048)
      org_name = issuer.name.to_s.encode("ASCII", invalid: :replace, undef: :replace, replace: "").strip.presence || "Fidecard Comercio"

      subject = OpenSSL::X509::Name.new([
        [ "C", "AR" ],
        [ "O", org_name.first(64) ],
        [ "CN", "fidecard_#{issuer.cuit}" ],
        [ "serialNumber", "CUIT #{issuer.cuit}" ]
      ])

      request = OpenSSL::X509::Request.new
      request.version = 0
      request.subject = subject
      request.public_key = key.public_key
      request.sign(key, OpenSSL::Digest::SHA256.new)

      issuer.update!(
        arca_private_key_pem: key.to_pem,
        arca_cert_pem: nil,
        arca_cert_expires_at: nil,
        arca_ta_token: nil,
        arca_ta_sign: nil,
        arca_ta_expires_at: nil
      )

      request.to_pem
    end

    def self.install_certificate!(issuer, cert_pem)
      raise Error, "Primero generá una clave privada y solicitud CSR." if issuer.arca_private_key_pem.blank?
      raise Error, "Subí o pegá un certificado X.509 (.crt) en formato PEM." if cert_pem.blank?

      cert = OpenSSL::X509::Certificate.new(cert_pem)
      key  = OpenSSL::PKey::RSA.new(issuer.arca_private_key_pem)

      unless cert.check_private_key(key)
        raise Error, "El certificado no corresponde a la clave privada generada para este emisor."
      end

      issuer.update!(
        arca_cert_pem: cert.to_pem,
        arca_cert_expires_at: cert.not_after,
        arca_ta_token: nil,
        arca_ta_sign: nil,
        arca_ta_expires_at: nil
      )

      cert
    rescue OpenSSL::X509::CertificateError, OpenSSL::PKey::RSAError => e
      raise Error, "Certificado X.509 inválido: #{e.message}"
    end
  end
end
