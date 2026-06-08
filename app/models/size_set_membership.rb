class SizeSetMembership < ApplicationRecord
  # Associations
  belongs_to :size_set
  belongs_to :size

  # Validations
  validates :size_id, uniqueness: { scope: :size_set_id }
end
