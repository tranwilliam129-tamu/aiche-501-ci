class Role < ApplicationRecord
  has_many :members, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.strip.downcase }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
