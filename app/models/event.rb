class Event < ApplicationRecord
  # An event can have many members through attendance records.
  has_many :attendances
  has_many :members, through: :attendances
end