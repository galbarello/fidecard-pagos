class User < ApplicationRecord
  attr_accessor :password
  before_save :prepare_password

  validates :username, :comercio, :nombre, presence: true
  validates :username, :email, uniqueness: true, allow_blank: true
  validates :username, format: { with: /\A[-\w\._@]+\z/i, message: "should only contain letters, numbers, or .-_@" }, allow_blank: true
  validates :email, format: { with: /\A[-a-z0-9_+\.]+\@([-a-z0-9]+\.)+[a-z0-9]{2,}\z/i }
  validates :password, presence: true, on: :create
  validates :password, confirmation: true
  validates :password, length: { minimum: 4 }, allow_blank: true

  # login can be either username or email address
  def self.authenticate(login, pass)
    user = find_by(username: login) || find_by(email: login)
    return user if user && user.password_hash == user.encrypt_password(pass)
  end

  def encrypt_password(pass)
    BCrypt::Engine.hash_secret(pass, password_salt)
  end

  private

  def prepare_password
    unless password.blank?
      self.password_salt = BCrypt::Engine.generate_salt
      self.password_hash = encrypt_password(password)
    end
  end
end
