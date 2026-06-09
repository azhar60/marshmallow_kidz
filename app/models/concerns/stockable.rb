# Stockable — weighted-average inventory costing shared by every stockable
# (ProductVariant, RawMaterial, Consumable).
#
# on_hand_qty and avg_cost are DERIVED from the stockable's stock movements via
# a moving weighted average that replays the active (non-reversed) movements in
# chronological order. Replaying — rather than blending incrementally — is what
# makes a void exact: a reversed inbound simply drops out of the replay, so the
# prior quantity and cost are restored without ever trying to "un-blend".
module Stockable
  extend ActiveSupport::Concern

  included do
    has_many :stock_movements, as: :stockable, dependent: :restrict_with_error
  end

  # Records a stock movement, then recomputes on_hand_qty / avg_cost.
  # Inbound (quantity > 0) blends the weighted-average cost.
  # Outbound (quantity < 0) reduces on_hand_qty; avg_cost is unchanged.
  # No overselling guard here — higher-level layers (e.g. Purchase) enforce that.
  def apply_movement!(quantity:, unit_cost: 0, stage: :finished, source: nil)
    transaction do
      stock_movements.create!(quantity:, unit_cost:, stage:, source:)
      recompute_stock!
    end
  end

  # Replays active movements as a moving weighted average and persists the
  # result. Safe to call after flagging movements reversed (the void path).
  def recompute_stock!
    qty = BigDecimal("0")
    avg = BigDecimal("0")

    stock_movements.active.order(:created_at, :id).each do |mv|
      mv_qty = mv.quantity.to_d
      if mv_qty.positive?
        new_qty = qty + mv_qty
        avg = ((qty * avg) + (mv_qty * mv.unit_cost.to_d)) / new_qty unless new_qty.zero?
        qty = new_qty
      else
        qty += mv_qty # outbound leaves avg_cost unchanged
      end
    end

    update_columns(
      on_hand_qty: normalize_on_hand(qty),
      avg_cost: avg.round(2),
      updated_at: Time.current
    )
  end

  private

  # on_hand_qty is an integer column for ProductVariant/Consumable (whole pieces)
  # and a decimal column for RawMaterial (fractional yards/meters). Match it.
  def normalize_on_hand(qty)
    self.class.columns_hash["on_hand_qty"].type == :integer ? qty.round : qty
  end
end
