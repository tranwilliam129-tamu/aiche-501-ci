class Member < ApplicationRecord
  belongs_to :role

  # A member can attend many events through attendance records.
  has_many :attendances, dependent: :destroy
  has_many :events, through: :attendances

  normalizes :email, with: ->(email) { email.strip.downcase }

  # Email-only profiles are valid; completing the other fields is optional.
  validates :email, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  validates :google_uid, uniqueness: true, allow_nil: true
  validates :google_uid, format: { with: /\A\S+\z/ }, allow_nil: true

  def full_name
    [ first_name, last_name ].compact_blank.join(" ").presence || google_name.to_s
  end
end
