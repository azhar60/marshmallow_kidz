class RawMaterial < ApplicationRecord
  # Weighted-average costing + stock_movements association (shared concern).
  include Stockable

  # ------------------------------------------------------------------ #
  # Enums                                                                #
  # ------------------------------------------------------------------ #
  enum :unit, { yard: 0, meter: 1, piece: 2, spool: 3, kilogram: 4 }

  # ------------------------------------------------------------------ #
  # Normalization                                                        #
  # ------------------------------------------------------------------ #
  # Strip + collapse internal whitespace. `normalizes` also applies to finder
  # query values, so find_or_create_for matches regardless of stray spaces.
  normalizes :name, with: ->(n) { n.to_s.strip.gsub(/\s+/, " ") }

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  validates :name, presence: true, uniqueness: true
  validates :unit, presence: true

  # ------------------------------------------------------------------ #
  # Scopes                                                               #
  # ------------------------------------------------------------------ #
  scope :active, -> { where(active: true) }

  # ------------------------------------------------------------------ #
  # Class methods                                                        #
  # ------------------------------------------------------------------ #
  # Returns the existing material (matched on normalized name) or creates one,
  # locking the unit at creation time.
  def self.find_or_create_for(name:, unit:)
    find_or_create_by!(name: name) { |rm| rm.unit = unit }
  end
end
