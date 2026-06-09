class PurchaseLine < ApplicationRecord
  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  belongs_to :purchase, inverse_of: :lines
  belongs_to :stockable, polymorphic: true

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  validates :quantity,  numericality: { other_than: 0 }
  validates :unit_cost, numericality: { greater_than_or_equal_to: 0 }

  # ------------------------------------------------------------------ #
  # Callbacks                                                            #
  # ------------------------------------------------------------------ #
  before_validation :compute_line_total

  private

  def compute_line_total
    self.line_total = (quantity || 0).to_d * (unit_cost || 0).to_d
  end
end
