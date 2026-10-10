class Event < ApplicationRecord
  STATUSES = %w[open rescheduled canceled finished].freeze

  belongs_to :event_type
  validates_associated :event_type

  # An event can have many members through attendance records.
  has_many :attendances
  has_many :members, through: :attendances

  scope :in_year, ->(year) { where(date: Date.new(year, 1, 1)..Date.new(year, 12, 31)) }

  validates :name, :date, :event_type, :location, presence: true
  validates :status, inclusion: { in: STATUSES }
end
