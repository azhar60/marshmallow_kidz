class StockMovement < ApplicationRecord
  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  belongs_to :stockable, polymorphic: true
  belongs_to :source,    polymorphic: true, optional: true

  # ------------------------------------------------------------------ #
  # Enums                                                                #
  # ------------------------------------------------------------------ #
  enum :stage, { raw: 0, wip: 1, finished: 2 }

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  validates :quantity,  numericality: { other_than: 0 }
  validates :unit_cost, numericality: { greater_than_or_equal_to: 0 }
end
