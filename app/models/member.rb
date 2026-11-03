class Member < ApplicationRecord
  CLASSIFICATIONS = [
    "Freshman",
    "Sophomore",
    "Junior",
    "Senior",
    "Graduate Student (Master's)",
    "Graduate Student (Doctoral)",
    "Non-Degree Seeking",
    "Other / Prefer Not to Say"
  ].freeze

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

  def self.attendance_leaderboard
    left_joins(:attendances)
      .select("members.*, COUNT(attendances.id) AS attendance_count")
      .group("members.id")
      .order(Arel.sql("COUNT(attendances.id) DESC"), :last_name, :first_name, :id)
  end

  def self.search_by_name(query)
    # Match every word, in any order. Fall back to Google names only when the
    # profile has no first/last name, as full_name does for the directory label.
    query.to_s.split.reduce(all) do |members, term|
      members.where(
        "COALESCE(NULLIF(REGEXP_REPLACE(CONCAT_WS(' ', first_name, last_name), '^[[:space:]]+|[[:space:]]+$', '', 'g'), ''), google_name, '') ILIKE ?",
        "%#{sanitize_sql_like(term)}%"
      )
    end
  end

  def full_name
    [ first_name, last_name ].compact_blank.join(" ").presence || google_name.to_s
  end
end
