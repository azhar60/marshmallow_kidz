class ProductVariant < ApplicationRecord
  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  belongs_to :article
  belongs_to :design
  belongs_to :size
  belongs_to :color, optional: true

  has_one_attached :photo

  has_many :stock_movements, as: :stockable, dependent: :restrict_with_error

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
  # Stock movement — public interface                                    #
  # ------------------------------------------------------------------ #
  # Records a stock movement and recomputes on_hand_qty / avg_cost.
  # Inbound (quantity > 0): updates weighted-average cost.
  # Outbound (quantity < 0): decreases on_hand_qty; avg_cost unchanged.
  # No overselling guard here — higher-level layers handle that.
  def apply_movement!(quantity:, unit_cost: 0, stage: :finished, source: nil)
    transaction do
      stock_movements.create!(quantity:, unit_cost:, stage:, source:)
      recompute_stock!(quantity:, unit_cost:)
    end
  end

  # ------------------------------------------------------------------ #
  # Private                                                              #
  # ------------------------------------------------------------------ #
  private

  def recompute_stock!(quantity:, unit_cost:)
    old_qty = on_hand_qty
    old_avg = avg_cost.to_d
    new_qty = old_qty + quantity

    new_avg = weighted_average(old_qty, old_avg, quantity, unit_cost)

    # update_columns skips validations/callbacks (we don't want the create-only
    # label/internal_code callbacks or the uniqueness check re-firing on a derived
    # recompute), but we set updated_at explicitly so cache keys / ETags stay fresh.
    update_columns(on_hand_qty: new_qty, avg_cost: new_avg.round(2), updated_at: Time.current)
  end

  # Weighted-average formula for inbound stock.
  # Outbound movements leave avg_cost unchanged.
  def weighted_average(old_qty, old_avg, in_qty, in_cost)
    return old_avg unless in_qty.positive?

    old_total = BigDecimal(old_qty.to_s) * old_avg
    in_total  = BigDecimal(in_qty.to_s) * BigDecimal(in_cost.to_s)
    new_qty   = BigDecimal((old_qty + in_qty).to_s)

    (old_total + in_total) / new_qty
  end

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
