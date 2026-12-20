class Product < ApplicationRecord
  include StoreScoped

  ALLOWED_PHOTO_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze
  MAX_PHOTO_SIZE = 5.megabytes

  has_one_attached :photo
  has_many :order_items, dependent: :nullify
  has_many :stock_movements, dependent: :destroy

  before_validation :normalize_ean

  validates :name, presence: true
  validates :price, presence: true, numericality: { greater_than: 0 }
  validates :cost_price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :stock_quantity, numericality: { only_integer: true }
  validates :min_stock_threshold, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :ean, uniqueness: { scope: :store_id }, allow_blank: true
  validate :validate_photo

  scope :active, -> { where(active: true) }
  scope :low_stock, -> { active.where("stock_quantity <= min_stock_threshold") }
  scope :search, ->(query) {
    return all if query.blank?

    term = "%#{sanitize_sql_like(query.to_s.strip)}%"
    where("name LIKE :q OR ean LIKE :q OR category LIKE :q", q: term)
  }

  def low_stock?
    stock_quantity <= min_stock_threshold
  end

  def out_of_stock?
    stock_quantity <= 0
  end

  private

  def normalize_ean
    self.ean = ean.to_s.strip.presence
  end

  def validate_photo
    return unless photo.attached?

    unless ALLOWED_PHOTO_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "debe ser una imagen JPEG, PNG, WebP o GIF")
    end

    if photo.blob.byte_size > MAX_PHOTO_SIZE
      errors.add(:photo, "no puede superar los 5 MB")
    end
  end
end
