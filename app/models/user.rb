class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy, inverse_of: :user

  normalizes :username, with: ->(u) { u.strip.downcase }

  validates :username, presence: true, uniqueness: true

  enum :role, { sales: 0, owner: 1 }
end
