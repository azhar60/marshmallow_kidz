class Consumable < ApplicationRecord
  # Weighted-average costing + stock_movements association (shared concern).
  include Stockable

  # ------------------------------------------------------------------ #
  # Enums                                                                #
  # ------------------------------------------------------------------ #
  enum :kind, { card: 0, label: 1, tag: 2 }

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  validates :kind, presence: true, uniqueness: true

  # ------------------------------------------------------------------ #
  # Scopes                                                               #
  # ------------------------------------------------------------------ #
  scope :active, -> { where(active: true) }

  # ------------------------------------------------------------------ #
  # Class methods                                                        #
  # ------------------------------------------------------------------ #
  # Live per-garment branding cost = average unit cost of one card + one label
  # + one tag. Derived from current weighted-average unit costs, so it updates
  # automatically as new consumable purchases shift the averages.
  def self.branding_cost_per_garment
    sum(:avg_cost)
  end
end
