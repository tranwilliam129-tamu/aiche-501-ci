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
  validates :check_in_code, format: { with: /\A[A-Z0-9]{8}\z/ }, allow_nil: true

  def generate_check_in_code!(replace: false)
    with_lock do
      return check_in_code if check_in_code.present? && !replace

      loop do
        candidate = SecureRandom.alphanumeric(8).upcase
        next if self.class.exists?(check_in_code: candidate)

        begin
          # A savepoint lets us retry a rare collision with another event.
          self.class.transaction(requires_new: true) { update!(check_in_code: candidate) }
          break
        rescue ActiveRecord::RecordNotUnique
          reload
        end
      end

      check_in_code
    end
  end

  def valid_check_in_code?(submitted_code)
    return false unless check_in_code.present? && submitted_code.is_a?(String)

    ActiveSupport::SecurityUtils.secure_compare(check_in_code, submitted_code.strip.upcase)
  end
end
