class EventType < ApplicationRecord
  has_many :events, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  # Resolve names for seeds and setup, saving a new type only when the caller saves.
  def self.from_name(name)
    normalized_name = name.to_s.strip
    return if normalized_name.empty?

    where("lower(name) = lower(?)", normalized_name).first || new(name: normalized_name)
  end
end
