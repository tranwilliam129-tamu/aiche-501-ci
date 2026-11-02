class Major < ApplicationRecord
  ADD_NEW_VALUE = "__add_new_major__"
  DEFAULT_NAMES = [
    "Biomedical Engineering",
    "Chemical Engineering",
    "Chemistry",
    "Environmental Engineering",
    "Materials Science",
    "Mechanical Engineering"
  ].freeze

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  def self.from_name(name)
    normalized_name = name.to_s.strip
    return if normalized_name.empty?

    where("lower(name) = lower(?)", normalized_name).first || new(name: normalized_name)
  end
end
