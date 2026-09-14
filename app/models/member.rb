class Member < ApplicationRecord
  # A member can attend many events through attendance records.
  has_many :attendances
  has_many :events, through: :attendances
end