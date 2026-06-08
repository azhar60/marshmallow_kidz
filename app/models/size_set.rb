class SizeSet < ApplicationRecord
  # Associations
  has_many :size_set_memberships, dependent: :destroy
  has_many :sizes, through: :size_set_memberships

  # Validations
  validates :name, presence: true, uniqueness: true

  # Scopes
  scope :active, -> { where(active: true) }

  # Returns the number of sizes in this set (one piece per size).
  def piece_count
    sizes.size
  end
end
