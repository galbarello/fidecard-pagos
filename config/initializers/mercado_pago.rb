module MercadoPagoConfig
  API_BASE_URL = "https://api.mercadopago.com".freeze

  module_function

  def access_token
    ENV["MERCADO_PAGO_ACCESS_TOKEN"].presence
  end

  def public_key
    ENV["MERCADO_PAGO_PUBLIC_KEY"].presence
  end

  def pos_id
    ENV["MERCADO_PAGO_POS_ID"].presence
  end

  def webhook_secret
    ENV["MERCADO_PAGO_WEBHOOK_SECRET"].presence || (mock_mode? ? "mock_webhook_secret" : nil)
  end

  def locale
    ENV["MERCADO_PAGO_LOCALE"].presence || "es-AR"
  end

  def notification_url
    ENV["MERCADO_PAGO_NOTIFICATION_URL"].presence
  end

  # Offline mocking infrastructure:
  # - Always enabled when MERCADO_PAGO_MOCK=true
  # - Enabled by default in test (unless MERCADO_PAGO_MOCK=false)
  # - Enabled by default in development when MERCADO_PAGO_ACCESS_TOKEN is unset
  # - Never enabled implicitly in production (requires explicit MERCADO_PAGO_MOCK=true)
  def mock_mode?
    return true if ENV["MERCADO_PAGO_MOCK"] == "true"
    return false if ENV["MERCADO_PAGO_MOCK"] == "false"

    Rails.env.test? || (Rails.env.development? && access_token.blank?)
  end

  def qr_configured?
    mock_mode? || (access_token.present? && pos_id.present?)
  end

  def card_configured?
    mock_mode? || (access_token.present? && public_key.present?)
  end

  def webhook_configured?
    webhook_secret.present?
  end

  def default_payment_provider
    configured = ENV["DEFAULT_PAYMENT_PROVIDER"].presence
    return configured if configured.in?(Order::PAYMENT_PROVIDERS)

    if qr_configured?
      "mercado_pago_qr"
    elsif card_configured?
      "mercado_pago"
    else
      "mercado_pago_qr"
    end
  end
end
