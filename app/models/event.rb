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
  normalizes :check_in_code, with: ->(code) { code.strip.upcase }
  validates :check_in_code, format: { with: /\A[A-Z0-9-]{4,32}\z/,
    message: "must be 4–32 letters, numbers, or hyphens" },
    uniqueness: { message: "is already used by another event. Choose a different code" }, allow_nil: true

  def valid_check_in_code?(submitted_code)
    return false unless check_in_code.present? && submitted_code.is_a?(String)

    ActiveSupport::SecurityUtils.secure_compare(check_in_code, submitted_code.strip.upcase)
  end
end
