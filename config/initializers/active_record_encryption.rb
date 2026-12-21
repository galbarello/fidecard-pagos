# Configure Rails 8 Active Record Encryption for per-issuer ARCA certificates & private keys.
# Production deployments should set ACTIVE_RECORD_ENCRYPTION_* environment variables.
# Development, test, and local Docker demos derive deterministic fallback keys from secret_key_base.
secret = ENV["SECRET_KEY_BASE"].presence || Rails.application.secret_key_base
keygen = ActiveSupport::KeyGenerator.new(secret)

ActiveRecord::Encryption.configure(
  primary_key: ENV["ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY"].presence || keygen.generate_key("ar-enc-primary", 32).unpack1("H*"),
  deterministic_key: ENV["ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY"].presence || keygen.generate_key("ar-enc-deterministic", 32).unpack1("H*"),
  key_derivation_salt: ENV["ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT"].presence || keygen.generate_key("ar-enc-salt", 32).unpack1("H*")
)
