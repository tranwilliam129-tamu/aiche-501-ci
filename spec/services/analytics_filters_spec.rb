require "rails_helper"

RSpec.describe AnalyticsFilters do
  include_context "sample records"

  let(:today) { Date.new(2026, 11, 1) }

  {
    "week" => [ "2026-10-26", "2026-11-01" ],
    "month" => [ "2026-11-01", "2026-11-30" ],
    "semester" => [ "2026-08-01", "2026-12-31" ],
    "year" => [ "2026-01-01", "2026-12-31" ]
  }.each do |period, dates|
    it "[A5T-24][Sunny day] uses inclusive #{period} boundaries based on event dates" do
      filter = described_class.new({ period: period }, today: today)
      first, last = dates.map { |date| Date.iso8601(date) }
      expect([ filter.start_date, filter.end_date ]).to eq([ first, last ])
      event.update!(date: first, created_at: first - 20)
      other_event.update!(date: last)
      expect(filter.events).to contain_exactly(event, other_event)
      event.update!(date: first - 1)
      other_event.update!(date: last + 1)
      expect(filter.events).to be_empty
    end
  end

  [ [ 1, 1, 5 ], [ 5, 1, 5 ], [ 6, 6, 7 ], [ 7, 6, 7 ], [ 8, 8, 12 ], [ 12, 8, 12 ] ].each do |month, first, last|
    it "[A5T-24][Sunny day] selects the documented semester for month #{month}" do
      filter = described_class.new({}, today: Date.new(2026, month, 1))
      expect(filter.period).to eq("semester")
      expect(filter.start_date).to eq(Date.new(2026, first, 1))
      expect(filter.end_date).to eq(Date.new(2026, last, 1).end_of_month)
    end
  end

  it "[A5T-24][Sunny day] uses the current date in College Station across UTC midnight" do
    allow(Time).to receive(:current).and_return(Time.utc(2026, 8, 1, 2))
    expect(described_class.new.start_date).to eq(Date.new(2026, 6, 1))
  end

  it "[A5T-24][Sunny day] accepts a leap day and a single-day custom range" do
    filter = described_class.new({ period: "custom", start_date: "2024-02-29", end_date: "2024-02-29" })
    event.update!(date: "2024-02-29")
    other_event.update!(date: "2024-03-01")
    expect(filter.events).to contain_exactly(event)
  end

  it "[A5T-24][Sunny day] ignores stale custom dates when a preset is selected" do
    filter = described_class.new({ period: "year", start_date: "bad", end_date: "bad" }, today: today)
    expect(filter.start_date).to eq(Date.new(2026, 1, 1))
  end

  [ {}, { start_date: "2026-11-01" }, { start_date: "2026-02-30", end_date: "2026-03-01" },
    { start_date: "2026-11-02", end_date: "2026-11-01" }, { start_date: "0000-01-01", end_date: "0000-01-02" },
    { start_date: "2000-01-01", end_date: "2026-01-01" }, { start_date: [ "2026-01-01" ] } ].each do |dates|
    it "[A5T-24][Rainy day] rejects invalid custom dates #{dates.inspect}" do
      expect { described_class.new(dates.merge(period: "custom")) }.to raise_error(AnalyticsFilters::Invalid)
    end
  end

  [ { period: "unknown" }, { period: [ "week" ] }, { event_id: "1 OR 1=1" }, { event_type_id: "999999999999999999999" },
    { search: { bad: "value" } } ].each do |params|
    it "[A5T-24][Rainy day] rejects malformed filter values #{params.inspect}" do
      expect { described_class.new(params) }.to raise_error(AnalyticsFilters::Invalid)
    end
  end

  it "[A5T-24][Sunny day] combines event, type, date, and literal name filters" do
    event.update!(name: "Meeting 100%_Ready", date: today)
    other_event.update!(date: today)
    filter = described_class.new({ period: "year", event_type_id: event.event_type_id.to_s,
      event_id: event.id.to_s, search: "100%_ready" }, today: today)
    expect(filter.events).to contain_exactly(event)
    event.update!(name: "Meeting 100XXReady")
    expect(filter.events).to be_empty
  end

  it "[A5T-24][Sunny day] excludes canceled and undated events while including upcoming events" do
    event.update!(status: "canceled", date: today)
    other_event.update!(date: today + 5)
    filter = described_class.new({ period: "semester" }, today: today)
    expect(filter.events).to contain_exactly(other_event)
    other_event.update_column(:date, nil)
    expect(filter.events).to be_empty
  end
end
