class Major < ApplicationRecord
  # Includes Texas A&M engineering programs and common majors elsewhere.
  # Review against https://catalog.tamu.edu/undergraduate/engineering/ when updating.
  DEFAULT_NAMES = [
    "Accounting",
    "Aerospace Engineering",
    "Agricultural Engineering",
    "Animal Science",
    "Anthropology",
    "Applied Mathematics",
    "Architectural Engineering",
    "Architecture",
    "Art",
    "Biochemistry",
    "Biological and Agricultural Engineering",
    "Biology",
    "Biomedical Engineering",
    "Business",
    "Chemical Engineering",
    "Chemistry",
    "Civil Engineering",
    "Communications",
    "Computer Engineering",
    "Computer Science",
    "Construction Science",
    "Data Engineering",
    "Data Science",
    "Economics",
    "Education",
    "Electrical Engineering",
    "Electronic Systems Engineering Technology",
    "Engineering Management",
    "Engineering Technology",
    "English",
    "Environmental Engineering",
    "Environmental Science",
    "Finance",
    "General Engineering",
    "General Studies",
    "Geography",
    "Geology",
    "History",
    "Industrial Distribution",
    "Industrial Engineering",
    "Information Systems",
    "Information Technology",
    "Information Technology Service Management",
    "Interdisciplinary Engineering",
    "International Studies",
    "Journalism",
    "Kinesiology",
    "Management",
    "Manufacturing and Mechanical Engineering Technology",
    "Manufacturing Engineering",
    "Marine Engineering",
    "Marine Engineering Technology",
    "Marketing",
    "Materials Science",
    "Materials Science and Engineering",
    "Mathematics",
    "Mechanical Engineering",
    "Mechatronics Engineering",
    "Microbiology",
    "Mining Engineering",
    "Multidisciplinary Engineering Technology",
    "Music",
    "Neuroscience",
    "Nuclear Engineering",
    "Nursing",
    "Nutrition",
    "Ocean Engineering",
    "Other",
    "Petroleum Engineering",
    "Philosophy",
    "Physics",
    "Political Science",
    "Psychology",
    "Public Health",
    "Safety Engineering",
    "Sociology",
    "Software Engineering",
    "Space Engineering",
    "Statistics",
    "Supply Chain Management",
    "Systems Engineering",
    "Undecided"
  ].freeze

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  def self.select_names
    # Defaults work without reseeding; retain custom names from the existing catalog.
    (DEFAULT_NAMES + pluck(:name)).uniq(&:downcase).sort_by(&:downcase)
  end

  def self.from_name(name)
    normalized_name = name.to_s.strip
    return if normalized_name.empty?

    where("lower(name) = lower(?)", normalized_name).first || new(name: normalized_name)
  end
end
