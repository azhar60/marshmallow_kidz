class Size < ApplicationRecord
  # Associations
  has_many :size_set_memberships, dependent: :destroy
  has_many :size_sets, through: :size_set_memberships

  # Validations
  validates :number, presence: true, uniqueness: true, numericality: { only_integer: true }

  # Scopes
  scope :active, -> { where(active: true) }
end
