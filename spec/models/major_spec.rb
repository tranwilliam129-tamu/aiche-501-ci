require "rails_helper"

RSpec.describe Major, type: :model do
  it "[A5T-31][Sunny day] offers the engineering programs and broad alternatives without requiring seed data" do
    Major.delete_all
    names = Major.select_names
    expect(names).to include(
      "Aerospace Engineering", "Architectural Engineering", "Biological and Agricultural Engineering",
      "Biomedical Engineering", "Chemical Engineering", "Civil Engineering", "Computer Engineering",
      "Data Engineering", "Electrical Engineering", "Electronic Systems Engineering Technology",
      "Environmental Engineering", "Industrial Distribution", "Industrial Engineering", "Interdisciplinary Engineering",
      "Manufacturing and Mechanical Engineering Technology", "Materials Science and Engineering",
      "Mechanical Engineering", "Multidisciplinary Engineering Technology", "Nuclear Engineering",
      "Ocean Engineering", "Petroleum Engineering", "Space Engineering", "Software Engineering",
      "Computer Science", "Business", "Finance", "Accounting", "Biology", "Chemistry", "Mathematics",
      "Physics", "Psychology", "Economics", "Communications", "General Engineering", "General Studies", "Undecided", "Other"
    )
    expect(names).to eq(names.sort_by(&:downcase))
    expect(Major.count).to eq(0)
  end

  it "[A5T-31][Sunny day] retains custom catalog entries and avoids duplicate default names ignoring case" do
    Major.from_name("Polymer Science").save!
    Major.from_name("chemical engineering").save!
    names = Major.select_names
    expect(names).to include("Polymer Science", "Chemical Engineering")
    expect(names.count { |name| name.casecmp?("chemical engineering") }).to eq(1)
  end
end
