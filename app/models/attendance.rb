class Attendance < ApplicationRecord
  # Each attendance record connects one member to one event.
  belongs_to :member
  belongs_to :event
end