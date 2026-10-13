# Reference records are required in every environment, including after db:schema:load.
%w[student member officer president].each { |name| Role.find_or_create_by!(name: name) }
[ "Meeting", "Professional Development", "Service" ].each { |name| EventType.from_name(name).save! }

# Demo records are for local development only. Re-running seeds keeps existing records.
if Rails.env.development? || ENV["SEED_DEMO_DATA"] == "true"
  ActiveRecord::Base.transaction do
    member_data = [
      [ "Alex", "Morgan", "alex.morgan@example.com", "Chemical Engineering", "Junior" ],
      [ "Priya", "Patel", "priya.patel@example.com", "Chemical Engineering", "Senior" ],
      [ "Jordan", "Lee", "jordan.lee@example.com", "Mechanical Engineering", "Sophomore" ],
      [ "Sofia", "Garcia", "sofia.garcia@example.com", "Chemistry", "Freshman" ],
      [ "Ethan", "Brooks", "ethan.brooks@example.com", "Materials Science", "Graduate" ],
      [ "Maya", "Chen", "maya.chen@example.com", "Biomedical Engineering", "Junior" ],
      [ "Noah", "Williams", "noah.williams@example.com", "Chemical Engineering", "Sophomore" ],
      [ "Ava", "Johnson", "ava.johnson@example.com", "Environmental Engineering", "Senior" ]
    ]

    members = member_data.map do |first_name, last_name, email, major, classification|
      Member.find_or_create_by!(email: email) do |member|
        member.assign_attributes(first_name: first_name, last_name: last_name, major: major, classification: classification,
          role: Role.find_by!(name: "member"))
      end
    end

    event_data = [
      { name: "Fall Welcome Meeting", date: Date.current, event_type: "Meeting", location: "Jack E. Brown Building, Room 106",
        description: "Meet the chapter, learn about upcoming activities, and connect with fellow members." },
      { name: "Industry Speaker Night", date: Date.current + 7, event_type: "Professional Development", location: "Zachry Engineering Education Complex",
        description: "Hear from a practicing chemical engineer and bring your questions about internships and careers." },
      { name: "Chapter Service Day", date: Date.current + 14, event_type: "Service", location: "Aggie Park",
        description: "Join other members for a morning of community service. Meet at the park entrance." }
    ]

    events = event_data.map do |attributes|
      Event.find_or_create_by!(name: attributes[:name]) do |event|
        event.assign_attributes(attributes.merge(event_type: EventType.from_name(attributes[:event_type])))
      end
    end

    members.first(5).each do |member|
      Attendance.find_or_create_by!(member: member, event: events.first)
    end
  end

  puts "Demo data ready: #{Member.count} members, #{Event.count} events, #{Attendance.count} attendance records."
else
  puts "Reference data ready. Demo seeds only run in development."
end
