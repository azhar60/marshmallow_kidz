class Design < ApplicationRecord
  # Validations
  validates :name, presence: true, uniqueness: true

  # Scopes
  scope :active, -> { where(active: true) }
end
