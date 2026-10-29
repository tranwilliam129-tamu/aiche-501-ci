# AICHE-501

A small Rails attendance tracker for the American Institute of Chemical Engineers.
The Member, Role, Event, EventType, and Attendance models store people, their roles,
chapter events, shared event categories, and check-ins.

## Run locally

Use Ruby 3.4.6, Bundler 2.7.2, and a running PostgreSQL server. The database role
must be able to create the development and test databases. Set `DATABASE_USER`
and `DATABASE_PASSWORD` in your shell if your PostgreSQL setup requires them;
do not put credentials in source files.

The JSON gem is constrained to 2.x because Rails 8.0's session serializer uses
an option removed in JSON 3.

From the project directory:

```sh
bundle install
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
bin/rails server -b 0.0.0.0
```

Open http://localhost:3000. Google credentials are optional for local boot: without
both `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`, public pages work and the
navigation says **Google login is unavailable**. Protected actions still require
authentication; there is no demo login or role selector. For the course Docker
environment, run these commands inside the container at `/csce431/AICHE-501`.
The container must publish port 3000 to use the app from your host browser.

## Sign-in and attendance

- The top navigation groups browsing links separately from account controls.
  **Reports** contains **Attendance leaderboard** and **Yearly summary** for
  Officers and Presidents. The account menu contains **My profile** and **Sign out**.
- Officers and Presidents can view `/members/leaderboard` to see every directory
  profile and its all-time attendance, including zero check-ins. Choose from
  **Overall** (everyone), **Officers** (including the President), **Members**, or
  **Students**. The role filter is kept in the URL and
  preserved during automatic refreshes. Empty groups show a helpful message.
  Each view ranks totals highest first; ties share a rank (1, 1, 3), ordered by
  last name, first name, and profile ID. Missing names fall back to Google names or email. Counts come directly
  from attendance records, so check-ins and removals require no separate update.
  While visible, the page refreshes its table every 15 seconds and on refocus.
  Each refresh rechecks the stored role. Visitors and other roles cannot access it.
- The **How to use** button in the navigation opens `/help`, a short usage guide.
  Everyone can read the basics for browsing events, checking in, and editing their
  own profile. Signed-in Officers and Presidents also see instructions for managing
  events, members, roles, attendance, and yearly totals. The guide uses the stored
  role automatically; there is no role selector.
- Home, event lists, and event details are public. Google sign-in creates a session
  for a stored `Member` profile. New accounts receive the existing **Student** role,
  which represents a non-member. No profile-completion step is required.
- Returning users are identified by their unique Google account ID. First login
  links an existing email-only profile only when Google is authoritative for its
  verified email (Gmail or a hosted organization account). Roles, profile details,
  and attendance are preserved. Conflicting or untrusted links are rejected.
- Signed-in users check in as themselves; submitted email/member IDs cannot change
  that identity. **Sign out** clears the app session, not the Google browser session.
- Officers and Presidents enter their chosen code under **Event check-in code**
  on an event page and select **Save check-in code**. Use 4–32 letters, numbers,
  or hyphens; surrounding whitespace is ignored and codes are stored uppercase.
  Each event needs a different code. Only those roles can view or manage the saved
  code. Saving a different code replaces it immediately without changing existing
  attendance. Blank, invalid, or already-used codes show an error and preserve
  the previous code. Existing generated codes remain valid after migrating.
- Self check-in requires the current code for that specific event, including for
  Officers and Presidents. Codes ignore letter case and surrounding whitespace.
  Missing, incorrect, malformed, other-event, and replaced codes are rejected.
  Events without a code cannot accept self check-in until an officer saves one;
  this also applies to existing events after migrating. Existing attendance is kept.
  Officer-only manual attendance additions and removals still work without a code.
  Duplicate check-ins remain protected by model validation and a database index.
  Self check-in is limited to 10 attempts per minute per signed-in account;
  manual attendance corrections are unaffected. Codes are filtered from request
  logs, and event pages disable browser/Turbo caching of role-specific content.
- **My profile** lets every signed-in user (including Students) view their own
  information and attendance, then edit their name, major, and classification.
  All four fields remain optional. Officers and Presidents can also use **Edit
  profile** on other people's member pages. Email and Google identity are not
  editable in this form; role changes remain a separate officer action.
- Officers and Presidents can also view the member directory and attendance, create or
  edit events, see attendee lists, and remove attendance records. To manually
  add attendance, use **Add attendance for another person** on the event page.
- In the member directory, officers can use **Add member** to enter a member's
  email, optional name/major/classification, and role. Officer-created people default to Member;
  officers can select any saved role. The directory and profile show each person's
  role, and **Change role** on another person's profile updates it without editing
  other details. Users cannot change their own role. Initial Officer access is
  assigned through an authorized Rails console, as described in the setup guide.
  **Delete** asks for confirmation and
  removes that member along with their attendance records; events are preserved.
- Officers and Presidents can use **Search members by name** in the directory.
  Search matches partial names without regard to capitalization and accepts
  multiple name parts in any order. Select a result to open its profile, or use
  **Clear search** to restore the full directory. Searches without matches show
  a helpful message. Profiles with no first/last name can match their Google name.
- Events display an Open, Rescheduled, Canceled, or Finished status on their
  cards and details pages. Officers choose the status when creating or editing
  an event; new and existing events default to Open. To reschedule, edit the
  date and choose Rescheduled. Statuses are manual, so past events do not
  automatically become Finished. Check-in is still available for every status,
  including canceled, finished, and past events, with the correct check-in code.
- Event creation and editing use a dropdown of saved event types. Officers can
  use **Manage event types** on the Events page to add categories, edit names and
  descriptions, or delete unused categories. Renaming a category updates its label
  on existing events. Referenced categories cannot be deleted, including through
  direct requests. An empty type list links to management before an event can be created.
- Officers and Presidents can open **Yearly summary** from the Events page
  (`/events/summary`). It defaults to the current calendar year; enter another
  year and select **View summary** to see its total and the events counted.
  Each record is counted once by its event date, from January 1 through December 31,
  regardless of when it was created or how many people attended. All statuses
  are included, including canceled and upcoming events; this is a count of
  recorded events, not just events marked Finished. Years without events show 0.
  Rescheduling an event into another year moves it to that year's summary.
- Controller authorization protects officer pages and actions, including direct
  GET, POST, PATCH, and DELETE requests. The reusable checks live in
  `app/controllers/concerns/authentication.rb`. Only stored Officer and President
  roles grant officer access; Student, Member, and unknown roles do not.
- Emails are trimmed and lowercased. Model validation and a unique database
  index prevent repeated attendance for the same member and event. Check-in
  times use `Attendance#created_at` and are displayed in UTC.

Development seeds create **8 members, 3 events, and 5 attendance records**.
Re-running seeds does not duplicate records or overwrite edited event details.
An authenticated officer can use `ava.johnson@example.com` at the Fall Welcome Meeting for a manual check-in;
`alex.morgan@example.com` is already checked in there and demonstrates the
duplicate message. Demo records are skipped outside development unless
`SEED_DEMO_DATA=true`; reference roles and categories are always seeded.

## Verify

```sh
bin/rails db:migrate
bin/rails db:seed
bundle exec rspec
bin/rubocop
bin/brakeman --no-pager
bin/importmap audit
```

`bundle exec rspec` prints every example's description, grouped by feature, plus
failures and the final totals. It runs the entire suite, including tests outside
Sprint 2. Relevant existing tests have `[A5T-15][Sunny day]` or
`[A5T-15][Rainy day]` labels (using their own story ID).
See the [Sprint 2 test coverage map](docs/sprint_2_test_coverage.md) for the
specific examples, optional filtering commands, and missing coverage.

RSpec uses a separate `aiche_501_test` database and covers associations,
validations, database uniqueness, Google login/linking/logout, OAuth CSRF/state/PKCE,
session rotation, profile viewing/editing and ownership checks, direct-request authorization,
member creation/deletion and role assignment, event creation/editing and category
selection, yearly event totals and year boundaries, event-type management, attendance check-in/removal,
reference-data constraints, seed idempotency, and migration/backfill/rollback behavior.
Migration specs run in a temporary PostgreSQL schema inside a rolled-back transaction.
CI runs RSpec alongside
the existing Rails test tasks. The `/up` endpoint provides a server health check.
RSpec uses OmniAuth test identities and WebMock; no real Google credentials or
Google network requests are needed. Protocol tests stub Google's HTTP endpoints.

## Google OAuth setup on Heroku

See [the setup and testing guide](docs/google_oauth.md) for both `aiche-501-dev`
and `aiche-501-prod`, callback registration, Config Vars, migrations, safe initial
Officer assignment, and a manual checklist. Configuration and deployment are
separate operator steps; this feature does not automatically deploy anything.

## Role and event-type foundation

Each member now references one `Role`, and each event references one `EventType`.
Both references are required and protected by database foreign keys. Role and
event-type names are required and unique regardless of capitalization; assigned
roles and referenced event types cannot be deleted. Attendance still connects
members and events with a unique `(member_id, event_id)` pair.

The migrations create Student, Member, Officer, and President roles (stored in
lowercase), assign existing people the Member role, and convert existing event-type
text to references. Existing event names, dates, statuses, profiles, timestamps,
and attendance records are preserved. Category names are trimmed, and case variants
share the spelling from their first event. A blank legacy category stops the
event-type migration with the affected event IDs so it can be corrected explicitly.
Rollback restores category text using the shared name, not the original whitespace
or capitalization; rolling back Roles removes stored role assignments.

Run `bin/rails db:seed` after loading a fresh schema. Seeds populate the four roles
and Meeting, Professional Development, and Service categories in every environment;
demo people/events are created only in development or when `SEED_DEMO_DATA=true`.
Repeated seeds preserve assigned roles and edited events.

Member forms submit `role_id`, and event forms submit `event_type_id`. Both must
reference an existing record. The role-update endpoint accepts only `role_id`, so
it cannot change profile details. Member creation defaults to Member if a role is
omitted; an explicitly blank or invalid role is rejected. Event forms no longer
accept the old free-text `event_type` parameter or create categories implicitly.
Use the officer-only event-type management page to add categories first.
Internally, `Event#event_type` returns an `EventType` record; use `.name` for its
label and pass an `EventType` when creating events directly from Ruby.

Google login adds a unique nullable `google_uid` and optional `google_name` to the
existing member records. Names, majors, and classifications can remain incomplete.
The migration normalizes stored emails without changing profile IDs or attendance;
if normalized emails collide, it stops and reports the affected member IDs for
explicit resolution. It never merges accounts. A database constraint preserves
normalization alongside the existing unique email index. Rollback removes Google
identity fields but retains normalized emails, profiles, roles, and attendance.

Email import remains future work. Email-only Member profiles
are supported by the model; a later authorized import can upgrade Student profiles
without replacing their Google IDs or attendance. Any future matching of untrusted
third-party email accounts still needs independent ownership verification.

For a Windows checkout with CRLF binstubs inside the course Linux container, invoke
them with Ruby, for example `ruby bin/rails db:migrate` and `ruby bin/rubocop`.

This MVP intentionally omits email import, email/account-identity changes, event deletion, QR
codes, advanced analytics, financial features, and deployment changes.
