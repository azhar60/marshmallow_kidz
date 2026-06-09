class ProductVariant < ApplicationRecord
  # Weighted-average costing + stock_movements association (shared concern).
  include Stockable

  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  belongs_to :article
  belongs_to :design
  belongs_to :size
  belongs_to :color, optional: true

  has_one_attached :photo

  # ------------------------------------------------------------------ #
  # Enums                                                                #
  # ------------------------------------------------------------------ #
  enum :source_type, { manufactured: 0, purchased_own_label: 1, purchased_no_label: 2 }

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  # App-layer guard mirroring both partial DB indexes.
  # ActiveRecord uniqueness with a nil scope value matches other nil rows,
  # so this single validation covers both the color-present and color-nil cases.
  validates :size_id,
            uniqueness: {
              scope: [ :article_id, :design_id, :color_id ],
              message: "variant already exists for this article, design, color and size"
            }

  # ------------------------------------------------------------------ #
  # Callbacks                                                            #
  # ------------------------------------------------------------------ #
  before_validation :generate_label, on: :create
  after_create      :assign_internal_code

  # ------------------------------------------------------------------ #
  # Class methods                                                        #
  # ------------------------------------------------------------------ #
  # Returns the existing SKU row or creates a new one.
  # Idempotent for both color-set and color-nil cases.
  def self.find_or_create_for(article:, design:, size:, color: nil)
    find_or_create_by!(article: article, design: design, size: size, color: color)
  end

  # ------------------------------------------------------------------ #
  # Private                                                              #
  # ------------------------------------------------------------------ #
  private

  def generate_label
    return if label.present?

    parts = []
    parts << article.name.upcase.gsub(" ", "-") if article
    parts << design.name.upcase.gsub(" ", "-")  if design
    parts << color.name.upcase.gsub(" ", "-")   if color
    parts << size.number.to_s                   if size

    self.label = parts.join("-")
  end

  def assign_internal_code
    update_column(:internal_code, "MK%06d" % id)
  end
end
