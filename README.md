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

Open http://localhost:3000 and choose Member or Officer. For the course Docker
environment, run these commands inside the container at `/csce431/AICHE-501`.
The container must publish port 3000 to use the app from your host browser.

## Try the demo

- The first visit asks for a demo role. The navigation displays it and includes
  a **Switch role** link. This is session-based demo access, not authentication;
  anyone can choose Officer.
- Members can view the home page and events, then check in using their email.
- Officers can also view the member directory and member attendance, create or
  edit events, see attendee lists, and remove attendance records. To manually
  add attendance, enter the member's email in the event's check-in form.
- In the member directory, officers can use **Add member** to enter a member's
  name, email, major, classification, and role. New people default to Member;
  officers can select any saved role. The directory and profile show each person's
  role, and **Change role** on the profile updates it without editing other details.
  **Delete** asks for confirmation and
  removes that member along with their attendance records; events are preserved.
- Events display an Open, Rescheduled, Canceled, or Finished status on their
  cards and details pages. Officers choose the status when creating or editing
  an event; new and existing events default to Open. To reschedule, edit the
  date and choose Rescheduled. Statuses are manual, so past events do not
  automatically become Finished. Check-in is still available for every status,
  including canceled, finished, and past events.
- Event creation and editing use a dropdown of saved event types. Officers can
  use **Manage event types** on the Events page to add categories, edit names and
  descriptions, or delete unused categories. Renaming a category updates its label
  on existing events. Referenced categories cannot be deleted, including through
  direct requests. An empty type list links to management before an event can be created.
- Controller authorization protects officer pages and actions, including direct
  GET, POST, PATCH, and DELETE requests. The reusable checks live in
  `app/controllers/concerns/demo_authorization.rb`.
- Emails are trimmed and lowercased. Model validation and a unique database
  index prevent repeated attendance for the same member and event. Check-in
  times use `Attendance#created_at` and are displayed in UTC.

Development seeds create **8 members, 3 events, and 5 attendance records**.
Re-running seeds does not duplicate records or overwrite edited event details.
Try `ava.johnson@example.com` at the Fall Welcome Meeting for a new check-in;
`alex.morgan@example.com` is already checked in there and demonstrates the
duplicate message. Demo records are skipped outside development unless
`SEED_DEMO_DATA=true`; reference roles and categories are always seeded.

## Verify

```sh
bin/rails db:migrate
bin/rails db:seed
bundle exec rspec
bin/rubocop
```

RSpec uses a separate `aiche_501_test` database and covers associations,
validations, database uniqueness, role switching, direct-request authorization,
member creation/deletion and role assignment, event creation/editing and category
selection, event-type management, attendance check-in/removal,
reference-data constraints, seed idempotency, and migration/backfill/rollback behavior.
Migration specs run in a temporary PostgreSQL schema inside a rolled-back transaction.
CI runs RSpec alongside
the existing Rails test tasks. The `/up` endpoint provides a server health check.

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

Saved member roles are separate from the current Member/Officer demo session.
The demo selector and authorization behavior are unchanged: role assignments and
event-type management require the Officer demo session. Google sign-in, email
imports, and incomplete-profile onboarding are deferred to later phases; profile
details remain required today.

For a Windows checkout with CRLF binstubs inside the course Linux container, invoke
them with Ruby, for example `ruby bin/rails db:migrate` and `ruby bin/rubocop`.

This MVP intentionally omits real login, editing member profile details, event deletion, QR
codes, analytics, financial features, and deployment changes.
