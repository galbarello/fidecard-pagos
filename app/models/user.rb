class User < ApplicationRecord
  ROLES = %w[owner cashier].freeze

  belongs_to :store

  attr_accessor :password

  before_validation :assign_defaults, on: :create
  before_validation :ensure_store, on: :create
  before_save :prepare_password
  after_save :sync_store_name

  validates :username, :comercio, :nombre, presence: true
  validates :role, inclusion: { in: ROLES }
  validates :username, :email, uniqueness: true, allow_blank: true
  validates :username, format: { with: /\A[-\w\._@]+\z/i, message: "should only contain letters, numbers, or .-_@" }, allow_blank: true
  validates :email, format: { with: /\A[-a-z0-9_+\.]+\@([-a-z0-9]+\.)+[a-z0-9]{2,}\z/i }
  validates :password, presence: true, on: :create
  validates :password, confirmation: true
  validates :password, length: { minimum: 4 }, allow_blank: true

  # login can be either username or email address
  def self.authenticate(login, pass)
    user = find_by(username: login) || find_by(email: login)
    return nil unless user && user.anonymized_at.nil? && user.password_hash.present? && pass.present?

    computed = user.encrypt_password(pass)
    return user if computed.present? && ActiveSupport::SecurityUtils.secure_compare(user.password_hash, computed)

    nil
  end

  def owner?
    role == "owner"
  end

  def cashier?
    role == "cashier"
  end

  def encrypt_password(pass)
    BCrypt::Engine.hash_secret(pass, password_salt)
  end

  private

  def assign_defaults
    self.role = "owner" if role.blank?
  end

  def ensure_store
    return if store.present? || store_id.present?
    return if comercio.blank?

    self.store = Store.new(name: comercio)
  end

  def sync_store_name
    return unless owner? && store.present? && saved_change_to_comercio? && comercio.present?

    store.update_column(:name, comercio) if store.name != comercio
  end

  def prepare_password
    unless password.blank?
      self.password_salt = BCrypt::Engine.generate_salt
      self.password_hash = encrypt_password(password)
    end
  end
end
