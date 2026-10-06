class EventType < ApplicationRecord
  has_many :events, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  # Bridge the existing text form until event-type selection gets its own UI.
  # Build new types so the event and its type are saved in the same transaction.
  def self.from_name(name)
    normalized_name = name.to_s.strip
    return if normalized_name.empty?

    where("lower(name) = lower(?)", normalized_name).first || new(name: normalized_name)
  end
end
