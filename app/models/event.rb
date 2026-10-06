class Event < ApplicationRecord
  STATUSES = %w[open rescheduled canceled finished].freeze

  belongs_to :event_type
  validates_associated :event_type

  # An event can have many members through attendance records.
  has_many :attendances
  has_many :members, through: :attendances

  validates :name, :date, :event_type, :location, presence: true
  validates :status, inclusion: { in: STATUSES }
end
