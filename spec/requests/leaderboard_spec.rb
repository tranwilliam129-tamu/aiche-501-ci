require "rails_helper"

RSpec.describe "Attendance leaderboard", type: :request do
  include_context "sample records"

  def leaderboard_rows
    response.parsed_body.css("#attendance-leaderboard tbody tr").map do |row|
      [ row.at_css(".leaderboard-rank").text.to_i,
        row.at_css("th a")["href"],
        row.at_css(".attendance-total").text.delete(",").to_i ]
    end
  end

  %w[officer president].each do |role|
    it "[A5T-21][Sunny day] lets a #{role} see every member ranked by attendance, including zero totals" do
      viewer = sign_in_as(role)
      member.attendances.create!(event: event)
      other_member.attendances.create!(event: event)
      other_member.attendances.create!(event: other_event)
      student = Member.create!(email: "student@example.com", role: Role.find_or_create_by!(name: "student"))

      get leaderboard_members_path

      expect(response).to have_http_status(:ok)
      expect(leaderboard_rows).to eq([
        [ 1, member_path(other_member), 2 ],
        [ 2, member_path(member), 1 ],
        [ 3, member_path(viewer), 0 ],
        [ 3, member_path(student), 0 ]
      ])
      expect(response.body).to include(member.full_name, other_member.full_name, student.email)
      expect(response.parsed_body.at_css("nav a[href='#{leaderboard_members_path}']")["aria-current"]).to eq("page")
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.parsed_body.at_css('meta[name="turbo-cache-control"]')["content"]).to eq("no-cache")
    end
  end

  [ nil, "student", "member", "treasurer" ].each do |role|
    it "[A5T-21][Rainy day] blocks #{role || 'visitors'} from both the page and automatic refresh, even with a forged role" do
      sign_in_as(role) if role
      member.attendances.create!(event: event)

      [ {}, { "Turbo-Frame" => "attendance-leaderboard" } ].each do |headers|
        get leaderboard_members_path, params: { role: "president" }, headers: headers

        expect(response).to redirect_to(root_path)
        expect(response.body).not_to include(member.email, member.full_name, "attendance-leaderboard")
      end

      get root_path
      expect(response.parsed_body.at_css("a[href='#{leaderboard_members_path}']")).to be_nil
      expect(response.parsed_body.at_css(".reports-menu")).to be_nil
    end
  end

  it "[A5T-21][Sunny day] shares ranks for ties and keeps their order stable by name and ID" do
    viewer = sign_in_as("officer")
    twin = Member.create!(first_name: member.first_name, last_name: member.last_name,
      email: "another-alex@example.com", role: member_role)
    [ member, twin, other_member ].each { |person| person.attendances.create!(event: event) }

    get leaderboard_members_path

    expect(leaderboard_rows).to eq([
      [ 1, member_path(member), 1 ], [ 1, member_path(twin), 1 ],
      [ 1, member_path(other_member), 1 ], [ 4, member_path(viewer), 0 ]
    ])
  end

  it "[A5T-21][Sunny day] shows every profile when nobody has checked in, using Google names and emails as fallbacks" do
    sign_in_as("president")
    google_member = Member.create!(google_name: "Google Name", email: "google@example.com", role: member_role)
    email_member = Member.create!(email: "email-only@example.com", role: member_role)

    get leaderboard_members_path

    expect(leaderboard_rows.size).to eq(Member.count)
    expect(leaderboard_rows.map { |rank, _, count| [ rank, count ] }.uniq).to eq([ [ 1, 0 ] ])
    expect(response.parsed_body.at_css("main a[href='#{member_path(google_member)}']").text).to eq("Google Name")
    expect(response.parsed_body.at_css("main a[href='#{member_path(email_member)}']").text).to eq(email_member.email)
  end

  it "[A5T-21][Sunny day] reflects a member's own check-in on the next refresh and does not count duplicate check-ins" do
    viewer = sign_in_as("officer")
    member
    get leaderboard_members_path
    expect(leaderboard_rows.map(&:last)).to all(eq(0))

    sign_in(member)
    code = set_event_code
    post event_attendances_path(event), params: { check_in_code: code }
    post event_attendances_path(event), params: { check_in_code: code }
    expect(member.attendances.count).to eq(1)
    sign_in(viewer)
    get leaderboard_members_path, headers: { "Turbo-Frame" => "attendance-leaderboard" }

    expect(response).to have_http_status(:ok)
    expect(leaderboard_rows.first).to eq([ 1, member_path(member), 1 ])
    expect(response.parsed_body.at_css("turbo-frame#attendance-leaderboard")).to be_present
  end

  it "[A5T-21][Sunny day] reorders totals after manual attendance is added and removed" do
    sign_in_as("officer")
    member.attendances.create!(event: event)
    other_member
    post event_manual_attendances_path(event), params: { email: other_member.email }
    post event_manual_attendances_path(other_event), params: { email: other_member.email }

    get leaderboard_members_path
    expect(leaderboard_rows.first).to eq([ 1, member_path(other_member), 2 ])

    other_member.attendances.each do |attendance|
      delete event_attendance_path(attendance.event, attendance)
    end

    get leaderboard_members_path
    expect(leaderboard_rows.first).to eq([ 1, member_path(member), 1 ])
    expect(leaderboard_rows.find { |_, path, _| path == member_path(other_member) }.last).to eq(0)
  end

  it "[A5T-21][Rainy day] checks the stored role again when refreshing after access is revoked" do
    viewer = sign_in_as("officer")
    get leaderboard_members_path
    expect(response).to have_http_status(:ok)

    viewer.update!(role: member_role)
    get leaderboard_members_path, headers: { "Turbo-Frame" => "attendance-leaderboard" }

    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("You are not authorized to access that page.")
    expect(response.parsed_body.at_css("#attendance-leaderboard")).to be_nil
  end

  it "[A5T-21][Sunny day] removes deleted members from the leaderboard" do
    sign_in_as("president")
    member.attendances.create!(event: event)
    delete member_path(member)

    get leaderboard_members_path

    expect(leaderboard_rows.map { |_, path, _| path }).not_to include(member_path(member))
  end

  context "with role filters" do
    let!(:viewer) { sign_in_as("president") }
    let!(:officer) do
      Member.create!(first_name: "Olivia", last_name: "Officer", email: "officer@example.com",
        role: Role.find_or_create_by!(name: "officer"))
    end
    let!(:student) do
      Member.create!(first_name: "Sam", last_name: "Student", email: "student@example.com",
        role: Role.find_or_create_by!(name: "student"))
    end

    before do
      other_member
      member.attendances.create!(event: event)
      member.attendances.create!(event: other_event)
      officer.attendances.create!(event: event)
      student.attendances.create!(event: event)
    end

    it "[A5T-21][Sunny day] defaults to Overall and offers all four views, including every stored role in Overall" do
      custom_role = Member.create!(email: "treasurer@example.com", role: Role.find_or_create_by!(name: "treasurer"))
      get leaderboard_members_path

      links = response.parsed_body.css('nav[aria-label="Leaderboard views"] a')
      expect(links.map(&:text)).to eq(%w[Overall Officers Members Students])
      expect(links.map { |link| link["href"] }).to eq([
        leaderboard_members_path, leaderboard_members_path(role: "officer"),
        leaderboard_members_path(role: "member"), leaderboard_members_path(role: "student")
      ])
      expect(response.parsed_body.at_css('.leaderboard-filters [aria-current="page"]').text).to eq("Overall")
      expect(leaderboard_rows.map { |_, path, _| path }).to contain_exactly(
        *[ viewer, officer, member, other_member, student, custom_role ].map { |person| member_path(person) }
      )
    end

    { "officer" => "Officers", "member" => "Members", "student" => "Students" }.each do |role, label|
      it "[A5T-21][Sunny day] shows only #{label.downcase} with ranks recalculated and preserves the filter for refreshes" do
        expected_people = { "officer" => [ [ officer, 1 ], [ viewer, 0 ] ],
                            "member" => [ [ member, 2 ], [ other_member, 0 ] ],
                            "student" => [ [ student, 1 ] ] }.fetch(role)
        get leaderboard_members_path, params: { role: role }

        expect(response).to have_http_status(:ok)
        expect(leaderboard_rows).to eq(expected_people.each_with_index.map do |(person, count), index|
          [ index + 1, member_path(person), count ]
        end)
        expect(response.parsed_body.at_css('.leaderboard-filters [aria-current="page"]').text).to eq(label)
        expect(response.parsed_body.at_css(".leaderboard-table caption").text).to start_with(label)
        refresh_url = response.parsed_body.at_css('[data-controller="leaderboard-refresh"]')["data-leaderboard-refresh-url-value"]
        expect(refresh_url).to eq(leaderboard_members_path(role: role))
        initial_rows = leaderboard_rows

        get refresh_url, headers: { "Turbo-Frame" => "attendance-leaderboard" }

        expect(response).to have_http_status(:ok)
        expect(leaderboard_rows).to eq(initial_rows)
      end
    end

    it "[A5T-21][Sunny day] refreshes filtered attendance totals and reflects role changes without including other roles" do
      get leaderboard_members_path(role: "student")
      refresh_url = response.parsed_body.at_css('[data-controller="leaderboard-refresh"]')["data-leaderboard-refresh-url-value"]
      post event_manual_attendances_path(other_event), params: { email: student.email }

      get refresh_url, headers: { "Turbo-Frame" => "attendance-leaderboard" }
      expect(leaderboard_rows).to eq([ [ 1, member_path(student), 2 ] ])

      student.update!(role: member_role)
      get refresh_url, headers: { "Turbo-Frame" => "attendance-leaderboard" }

      expect(response).to have_http_status(:ok)
      expect(leaderboard_rows).to be_empty
      expect(response.body).to include("No people in this view yet.")
    end

    it "[A5T-21][Sunny day] shares ranks for ties within the selected role" do
      other_member.attendances.create!(event: event)
      other_member.attendances.create!(event: other_event)

      get leaderboard_members_path(role: "member")

      expect(leaderboard_rows).to eq([ [ 1, member_path(member), 2 ], [ 1, member_path(other_member), 2 ] ])
    end

    [ "unknown", [ "officer" ], { name: "officer" } ].each do |invalid_role|
      it "[A5T-21][Rainy day] falls back to Overall for unsupported or malformed role #{invalid_role.inspect}" do
        get leaderboard_members_path, params: { role: invalid_role }

        expect(response).to have_http_status(:ok)
        expect(leaderboard_rows.size).to eq(Member.count)
        expect(response.parsed_body.at_css('.leaderboard-filters [aria-current="page"]').text).to eq("Overall")
        expect(response.parsed_body.at_css('[data-controller="leaderboard-refresh"]')["data-leaderboard-refresh-url-value"]).to eq(leaderboard_members_path)
      end
    end

    it "[A5T-21][Rainy day] keeps every filtered view restricted to officers and presidents" do
      sign_in(student)

      %w[officer member student].each do |role|
        [ {}, { "Turbo-Frame" => "attendance-leaderboard" } ].each do |headers|
          get leaderboard_members_path, params: { role: role }, headers: headers

          expect(response).to redirect_to(root_path)
          expect(response.parsed_body.at_css("#attendance-leaderboard")).to be_nil
        end
      end
    end
  end
end
