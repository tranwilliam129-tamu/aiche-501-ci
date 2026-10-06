class Member < ApplicationRecord
  belongs_to :role

  # A member can attend many events through attendance records.
  has_many :attendances, dependent: :destroy
  has_many :events, through: :attendances

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :first_name, :last_name, :email, :major, :classification, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true

  def full_name
    [ first_name, last_name ].compact.join(" ")
  end
end
