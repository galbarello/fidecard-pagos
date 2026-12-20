require "securerandom"

class Customer < ApplicationRecord
  include StoreScoped

  has_many :loyalty_transactions, dependent: :destroy
  has_many :orders, dependent: :nullify

  before_validation :normalize_fields
  before_validation :assign_loyalty_code, on: :create

  validates :name, presence: true
  validates :phone, presence: true, uniqueness: { scope: :store_id }
  validates :loyalty_code, presence: true, uniqueness: true
  validates :points_balance, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :lifetime_points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :visits_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :email, format: { with: /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/ }, allow_blank: true

  scope :active, -> { where(active: true) }
  scope :search, ->(query) {
    return all if query.blank?

    term = "%#{sanitize_sql_like(query.to_s.strip)}%"
    where(
      "name LIKE :q OR phone LIKE :q OR document_number LIKE :q OR loyalty_code LIKE :q " \
      "OR instagram_handle LIKE :q OR facebook_handle LIKE :q OR tiktok_handle LIKE :q",
      q: term
    )
  }

  def social_profiles
    profiles = []
    if instagram_handle.present?
      profiles << { network: "Instagram", handle: "@#{instagram_handle}", url: "https://instagram.com/#{ERB::Util.url_encode(instagram_handle)}" }
    end
    if facebook_handle.present?
      profiles << { network: "Facebook", handle: facebook_handle, url: "https://facebook.com/#{ERB::Util.url_encode(facebook_handle)}" }
    end
    if tiktok_handle.present?
      profiles << { network: "TikTok", handle: "@#{tiktok_handle}", url: "https://www.tiktok.com/@#{ERB::Util.url_encode(tiktok_handle)}" }
    end
    profiles
  end

  def whatsapp_digits
    phone.to_s.gsub(/\D/, "")
  end

  def loyalty_qr_svg
    return nil if loyalty_code.blank?

    RQRCode::QRCode.new(loyalty_code).as_svg(
      color: "0f172a",
      shape_rendering: "crispEdges",
      module_size: 5,
      standalone: true,
      use_path: true,
      viewbox: true
    )
  end

  private

  def normalize_fields
    self.name = name.to_s.strip
    self.phone = phone.to_s.strip
    self.document_number = document_number.to_s.strip.presence
    self.email = email.to_s.strip.downcase.presence
    self.instagram_handle = sanitize_handle(instagram_handle)
    self.facebook_handle = sanitize_handle(facebook_handle)
    self.tiktok_handle = sanitize_handle(tiktok_handle)
  end

  def sanitize_handle(value)
    cleaned = value.to_s.strip.sub(/\A@+/, "")
    cleaned.presence
  end

  def assign_loyalty_code
    return if loyalty_code.present?

    loop do
      candidate = "FID-#{SecureRandom.alphanumeric(6).upcase}"
      unless Customer.exists?(loyalty_code: candidate)
        self.loyalty_code = candidate
        break
      end
    end
  end
end
