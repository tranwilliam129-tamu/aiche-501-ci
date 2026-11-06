require "rails_helper"

RSpec.describe AttendanceReport do
  include_context "sample records"

  it "[A5T-24][Sunny day] counts check-ins separately from distinct people and includes empty events in the average" do
    event.attendances.create!(member: member)
    event.attendances.create!(member: other_member)
    other_event.attendances.create!(member: member)
    empty = Event.create!(name: "No check-ins", date: Date.current, location: "Campus", event_type: event.event_type)
    report = described_class.new(Event.all)
    expect(report.total_attendance).to eq(3)
    expect(report.unique_attendees).to eq(2)
    expect(report.total_events).to eq(3)
    expect(report.average_attendance).to eq(1.0)
    expect(report.highest_events.map(&:id)).to eq([ event.id ])
    expect(report.lowest_events.map(&:id)).to eq([ empty.id ])
    expect(report.event_types).to contain_exactly({ label: "Meeting", count: 2 }, { label: "Professional Development", count: 1 })
  end

  it "[A5T-24][Sunny day] [A5T-4][Sunny day] keeps demographic counts distinct, scoped, and includes missing details in percentages" do
    member.update!(classification: " Junior ", major: " Chemical Engineering ")
    other_member.update!(classification: nil, major: "  ")
    outsider = Member.create!(email: "outsider@example.com", classification: "Senior", major: "Chemistry", role: member_role)
    event.attendances.create!(member: member)
    event.attendances.create!(member: other_member)
    other_event.attendances.create!(member: member)
    report = described_class.new(Event.all)
    expect(report.breakdown(:classification)).to eq([
      { label: "Junior", count: 1, percentage: 50.0 }, { label: "Not provided", count: 1, percentage: 50.0 }
    ])
    expect(report.breakdown(:major)).to eq([
      { label: "Chemical Engineering", count: 1, percentage: 50.0 }, { label: "Not provided", count: 1, percentage: 50.0 }
    ])
    expect(report.attendees).not_to include(outsider)
    expect(described_class.new(Event.where(id: other_event.id)).breakdown(:classification)).to eq([
      { label: "Junior", count: 1, percentage: 100.0 }
    ])
  end

  it "[A5T-24][Sunny day] has meaningful zero values with no events or no attendance" do
    [ Event.none, Event.where(id: event.id) ].each do |scope|
      report = described_class.new(scope)
      expect(report.total_attendance).to eq(0)
      expect(report.unique_attendees).to eq(0)
      expect(report.average_attendance).to eq(0.0)
      expect(report.breakdown(:major)).to eq([])
    end
  end

  it "[A5T-24][Sunny day] reports all tied highest and lowest events" do
    event.attendances.create!(member: member)
    other_event.attendances.create!(member: member)
    report = described_class.new(Event.all)
    expect(report.highest_events.map(&:id)).to contain_exactly(event.id, other_event.id)
    expect(report.lowest_events.map(&:id)).to contain_exactly(event.id, other_event.id)
  end

  it "[A5T-24][Sunny day] zero-fills daily trends and groups by event date instead of check-in time" do
    event.update!(date: "2026-11-02")
    event.attendances.create!(member: member, created_at: Time.utc(2026, 12, 1))
    rows = described_class.new(Event.all).trend(Date.new(2026, 11, 1), Date.new(2026, 11, 3))
    expect(rows.map { |row| row[:count] }).to eq([ 0, 1, 0 ])
    expect(rows.first[:label]).to eq("Nov 1, 2026")
  end

  it "[A5T-24][Sunny day] groups longer ranges into clipped weeks or months without losing check-ins" do
    event.update!(date: "2026-11-01")
    other_event.update!(date: "2026-12-31")
    [ event, other_event ].each { |record| record.attendances.create!(member: member) }
    report = described_class.new(Event.all)
    weeks = report.trend(Date.new(2026, 11, 1), Date.new(2026, 12, 31))
    expect(weeks.sum { |row| row[:count] }).to eq(2)
    expect(weeks.first[:label]).to eq("Nov 1, 2026")
    expect(weeks.last[:label]).to eq("Dec 28, 2026 – Dec 31, 2026")
    months = report.trend(Date.new(2026, 8, 1), Date.new(2026, 12, 31))
    expect(months.map { |row| row[:count] }).to eq([ 0, 0, 0, 1, 1 ])
  end
end
