# AICHE-501

A Ruby on Rails attendance tracker for the American Institute of Chemical Engineers (AIChE) chapter at Texas A&M University.

The Member, Role, Event, EventType, and Attendance models store people, their roles, chapter events, shared event categories, and check-ins.

## Table of Contents

- [Description](#description)
- [Features](#features)
- [Usage](#usage)
- [Requirements](#requirements)
  - [Internal Requirements](#internal-requirements)
  - [External Dependencies](#external-dependencies)
  - [Third-Party Libraries](#third-party-libraries)
- [Environment Variables and Required Files](#environment-variables-and-required-files)
- [Installation and Setup](#installation-and-setup)
- [Running the Application](#running-the-application)
- [Tests](#tests)
- [Deployment](#deployment)
- [CI/CD](#cicd)
- [Documentation](#documentation)
- [Support](#support)
- [Contact](#contact)
- [Credits and Acknowledgements](#credits-and-acknowledgements)
- [AI Use](#ai-use)

## Description

AICHE-501 is a web application designed to help the Texas A&M AIChE chapter manage events, members, and attendance.

The application allows members to view upcoming events, sign in using Google, and check into events using event-specific codes. Officers and Presidents can manage members, create events, update attendance records, and view attendance reports.

The application provides a centralized system for managing chapter participation while reducing the need for manual attendance tracking.

## Features

- **Google OAuth sign-in** — Users authenticate using their Google accounts. New users are assigned the Student role.
- **Role-based access control** — Student, Member, Officer, and President roles control access to administrative functions.
- **Event management** — Officers and Presidents can create and edit events, assign categories, and update event statuses.
- **Attendance tracking** — Users check into events using event-specific codes. Officers can also manually manage attendance.
- **Member management** — Officers and Presidents can add members, update profiles, change roles, and remove members.
- **Member search** — Search the member directory by first name, last name, or Google account name.
- **Attendance leaderboard** — Officers and Presidents can view all-time attendance rankings and filter by role.
- **Yearly event summary** — View the total number of recorded events for a selected calendar year.
- **Profile management** — Signed-in users can view and update their personal information.
- **Event-type management** — Officers can create, edit, and remove unused event categories.
- **In-app help guide** — Instructions are available for regular users and administrators.

## Usage

The **Attendance analytics** dashboard and individual event summaries are available to
Officers and Presidents under **Reports**. See [Reports](#reports) for charts, filters,
CSV exports, and counting rules.

1. Open the application in a browser.
2. Sign in with a Google account.
3. Browse the Events page and select an event to view its details.
4. Enter the event's check-in code to record attendance.
5. Open **My profile** to view attendance history and edit personal information.
6. Officers and Presidents can manage events, members, and attendance records using the administrative features.
7. Officers and Presidents can open **Reports** to view the Attendance leaderboard and Yearly summary.

For additional instructions, select **How to use** in the navigation menu. This opens `/help`, which provides instructions based on the user's account role.

### Sign-in and Attendance

- Home, event lists, and event details are public. Google sign-in creates a session for a stored `Member` profile. New accounts receive the existing **Student** role, which represents a non-member. No profile-completion step is required.
- Returning users are identified by their unique Google account ID. First login links an existing email-only profile only when Google is authoritative for its verified email (Gmail or a hosted organization account). Roles, profile details, and attendance are preserved. Conflicting or untrusted links are rejected.
- Signed-in users check in as themselves; submitted email/member IDs cannot change that identity. **Sign out** clears the application session, not the Google browser session.
- Officers and Presidents enter their chosen code under **Event check-in code** on an event page and select **Save check-in code**. Codes must contain 4–32 letters, numbers, or hyphens. Surrounding whitespace is ignored, and codes are stored uppercase.
- Each event requires a different code. Only Officers and Presidents can view or manage the saved code. Saving a different code replaces it immediately without changing existing attendance. Blank, invalid, or already-used codes show an error and preserve the previous code. Existing generated codes remain valid after migrating.
- Self check-in requires the current code for that specific event, including for Officers and Presidents. Codes ignore letter case and surrounding whitespace.
- Missing, incorrect, malformed, other-event, and replaced codes are rejected. Events without a code cannot accept self check-in until an officer saves one.
- Officer-only manual attendance additions and removals still work without a code. Duplicate check-ins remain protected by model validation and a database index.
- Self check-in is limited to 10 attempts per minute per signed-in account. Manual attendance corrections are unaffected.
- Codes are filtered from request logs, and event pages disable browser/Turbo caching of role-specific content.

### Member Management

- **My profile** lets every signed-in user view their own information and attendance, then edit their name, major, and classification. These fields remain optional.
- Officers and Presidents can use **Edit profile** on other people's member pages. Email and Google identity are not editable in this form.
- Officers and Presidents can view the member directory and attendance, create or edit events, see attendee lists, and remove attendance records.
- To manually add attendance, select **Add attendance for another person** on the event page.
- In the member directory, Officers can use **Add member** to enter a member's email, optional name/major/classification, and role. Officer-created people default to Member.
- **Change role** updates another person's role without editing other details. Users cannot change their own role. Initial Officer access is assigned through an authorized Rails console.
- **Delete** asks for confirmation and removes that member along with their attendance records. Events are preserved.
- **Search members by name** supports partial names without regard to capitalization and accepts multiple name parts in any order. **Clear search** restores the full directory.
- Profiles without first or last names can match their Google name.

### Event Management

- Events display an Open, Rescheduled, Canceled, or Finished status on their cards and details pages.
- Officers choose the status when creating or editing an event. New and existing events default to Open.
- To reschedule an event, edit the date and choose Rescheduled. Statuses are updated manually, so past events do not automatically become Finished.
- Check-in remains available for every event status, including canceled, finished, and past events, with the correct check-in code.
- Event creation and editing use a dropdown of saved event types.
- Officers can use **Manage event types** on the Events page to add categories, edit names and descriptions, or delete unused categories.
- Renaming a category updates its label on existing events. Referenced categories cannot be deleted.
- If no event types exist, the application links to category management before an event can be created.

### Reports

**Attendance Analytics and Individual Event Summaries (A5T-24 / A5T-4)**

Officers and Presidents can open **Reports → Attendance analytics** at `/analytics`.
The dashboard includes check-ins, distinct attendees, event totals, average attendance,
highest/lowest events (with ties), attendance trends, event comparisons, event-type totals,
and classification/major breakdowns. Students, Members, other roles, and signed-out users
cannot access either report or its CSV download, including through direct URLs.

- Filter by this week, month, semester, year, or an inclusive custom range (up to ten years).
  Event type, individual event, and literal event-name search combine with the date range.
  Select **Apply filters** to update everything; **Reset filters** restores this semester.
- Reporting dates use **America/Chicago** (College Station). Weeks run Monday–Sunday.
  Semester windows are **spring January 1–May 31**, **summer June 1–July 31**, and
  **fall August 1–December 31**. These stable reporting windows approximate academic
  terms; they are not the university's exact instructional calendar.
- Scope is based on the **event date**, not the time the check-in was entered. Canceled
  and undated events are excluded. All other statuses, upcoming events, and events with
  no attendance are included. Average attendance divides check-ins by all included events.
  This intentionally differs from the existing Yearly Summary, which includes all statuses.
- A person contributes at most one check-in per event. Someone attending three included
  events contributes **three check-ins** and **one unique attendee**. Demographics count
  distinct attendees in the filtered scope, including every role that actually attended.
  Missing/blank classification or major becomes **Not provided**, included in percentages.
  Profile information and roles reflect current values, since no historical snapshots exist.
- Trends use daily intervals for up to 32 inclusive days, weekly intervals for up to 121,
  and monthly intervals for longer ranges. Partial intervals are labeled with their actual
  boundaries; zero-check-in intervals remain visible. Charts include readable numbers.
- Select an event to open `/events/:id/summary`, also linked as **Attendance summary**
  from the event details page. The report includes event details, counts and percentages,
  attending Officers and Presidents, and an attendee table with name/email search,
  classification/major/role filters, and sorting. These table filters do not change the
  whole-event statistics. Returning to analytics preserves the dashboard filters.
- Canceled and undated events still have individual reports for auditing, with a visible
  explanation of their exclusion from dashboard totals. The existing check-in behavior is unchanged.
- **Export event totals (CSV)** exports matching events and counts. **Export attendees (CSV)**
  exports the current attendee-list filters and sort order, including UTC check-in times.
  Downloads use the same permissions and neutralize spreadsheet formula prefixes.

No new migrations, tables, gems, JavaScript packages, credentials, or environment variables
are required. Reports use existing associations, SQL aggregation/subqueries, and HTML/CSS
charts. The existing unique attendance index remains in place, and aggregates also count
distinct attendees per event.

**Attendance Leaderboard**

Officers and Presidents can view `/members/leaderboard` to see every directory profile and its all-time attendance, including zero check-ins.

Available filters include:

- Overall — everyone
- Officers — including the President
- Members
- Students

Each view ranks attendance totals from highest to lowest. Ties share the same rank (1, 1, 3), ordered by last name, first name, and profile ID. Missing names fall back to Google names or email.

The leaderboard automatically refreshes every 15 seconds while visible and refreshes when the page regains focus. Attendance additions and removals are reflected automatically.

**Yearly Summary**

Officers and Presidents can open **Yearly summary** from the Events page at `/events/summary`.

The summary defaults to the current calendar year. Users can enter another year and select **View summary** to see the total events and the events counted.

Each event is counted once based on its event date, regardless of how many people attended. All statuses are included, including canceled and upcoming events. Rescheduling an event into another year moves it to that year's summary.

## Requirements

### Internal Requirements

The application uses the following technologies:

| Component | Version / Requirement |
|---|---|
| Ruby | 3.4.6 |
| Ruby on Rails | Rails 8.x |
| Bundler | 2.7.2 |
| PostgreSQL | Running PostgreSQL server |
| Ruby gems | Listed in `Gemfile` and `Gemfile.lock` |
| Operating environment | Linux/Docker or compatible local environment |

The PostgreSQL database role must be able to create the development and test databases.

The JSON gem is constrained to version 2.x because of compatibility with the Rails session serializer.

### External Dependencies

| Dependency | Purpose | Download / Documentation |
|---|---|---|
| Docker | Containerized development environment | https://www.docker.com/products/docker-desktop |
| Git | Version control | https://git-scm.com/downloads |
| PostgreSQL | Database | https://www.postgresql.org/download/ |
| Heroku CLI | Deployment and application management | https://devcenter.heroku.com/articles/heroku-cli |
| Google Cloud Console | Google OAuth credentials | https://console.cloud.google.com/apis/credentials |

### Third-Party Libraries

The application's main libraries include the following. See `Gemfile` and `Gemfile.lock` for the complete dependency list and versions.

| Library | Purpose |
|---|---|
| `omniauth-google-oauth2` | Google OAuth authentication |
| `pg` | PostgreSQL adapter |
| `rspec-rails` | Automated testing |
| `rubocop` | Ruby code linting |
| `brakeman` | Rails security analysis |
| `importmap-rails` | JavaScript dependency management |
| `webmock` | Mocking external HTTP requests during tests |
| `json` | JSON processing and session serialization compatibility |

The application does not include AI or machine learning functionality.

## Environment Variables and Required Files

Google OAuth requires a Client ID and Client Secret, which can be obtained by creating OAuth credentials for a web application in the Google Cloud Console.

| Variable | Description |
|---|---|
| `GOOGLE_CLIENT_ID` | Google OAuth client ID |
| `GOOGLE_CLIENT_SECRET` | Google OAuth client secret |
| `DATABASE_USER` | PostgreSQL username, if required |
| `DATABASE_PASSWORD` | PostgreSQL password, if required |
| `SEED_DEMO_DATA` | Optional; set to `true` to create demo records outside development |

For local development, set the necessary variables in your environment before starting Rails.

For Heroku, configure these values using the application's **Settings → Config Vars**.

Never commit credentials or secrets to the repository.

Google credentials are optional for starting the application locally. Without both `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`, public pages remain accessible, but Google login is unavailable. Protected actions still require authentication.

Separate Google OAuth clients should be configured for development and production, with the appropriate authorized redirect URIs.

For additional setup instructions, see [Google OAuth Setup and Testing](docs/google_oauth.md).

## Installation and Setup

### Clone the Repository

```sh
git clone https://github.com/FA26-CSCE431-software-engineering/AICHE-501.git
cd AICHE-501
```

### Install Dependencies

Use Ruby 3.4.6, Bundler 2.7.2, and a running PostgreSQL server.

From the project directory:

```sh
bundle install
```

### Set Up the Database

```sh
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
```

The seed command populates the four roles (Student, Member, Officer, and President) and the initial event types (Meeting, Professional Development, and Service).

Development seeds also create **8 members, 3 events, and 5 attendance records**.

Re-running seeds does not duplicate records or overwrite edited event details. Demo records are skipped outside development unless `SEED_DEMO_DATA=true`.

### Docker Environment

For the course Docker development environment, run the installation and database commands inside the container at:

```sh
/csce431/AICHE-501
```

The container must publish port 3000 to access the application from the host browser.

For a Windows checkout with CRLF binstubs inside the Linux container, invoke commands using Ruby if necessary:

```sh
ruby bin/rails db:migrate
ruby bin/rubocop
```

## Running the Application

From the project directory, run:

```sh
bin/rails server -b 0.0.0.0
```

Then open:

http://localhost:3000

The application will be available in your browser.

To stop the server, press `Ctrl+C` in the terminal running Rails.

The `/up` endpoint provides a server health check.

## Tests

The application uses RSpec for automated testing, along with RuboCop, Brakeman, and importmap auditing for code quality and security.

### Running Tests

Run the following commands from the project directory:

```sh
bin/rails db:migrate
bin/rails db:seed
bundle exec rspec
bin/rubocop
bin/brakeman --no-pager
bin/importmap audit
```

`bundle exec rspec` prints each example's description, grouped by feature, along with failures and final totals.

RSpec uses a separate `aiche_501_test` database.

### Test Coverage

The test suite covers:

- Model associations and validations
- Database uniqueness and reference-data constraints
- Google login, account linking, and logout
- OAuth CSRF, state, PKCE, and session rotation
- Profile viewing, editing, and ownership checks
- Role-based access control and direct-request authorization
- Member creation, deletion, and role assignment
- Event creation, editing, and category management
- Yearly event totals and year boundaries
- Attendance check-in, manual additions, and removals
- Seed idempotency
- Database migration, backfill, and rollback behavior

RSpec uses OmniAuth test identities and WebMock, so real Google credentials or Google network requests are not needed.

Migration specs run in a temporary PostgreSQL schema inside a rolled-back transaction.

Relevant tests use user story labels such as `[A5T-15][Sunny day]` and `[A5T-15][Rainy day]`.

See the [Sprint 2 Test Coverage Map](docs/sprint_2_test_coverage.md) for specific examples, filtering commands, and missing coverage.

## Deployment

The application uses Heroku for deployment, with separate development and production applications.

| Environment | Heroku App | Git Branch |
|---|---|---|
| Development | `aiche-501-dev` | `dev` |
| Production | `aiche-501-prod` | `main` |

Repository:

https://github.com/FA26-CSCE431-software-engineering/AICHE-501

Production application:

https://aiche-501-prod-23b65f7d818e.herokuapp.com/

### Deployment Steps

1. Ensure the correct code has been merged into the appropriate Git branch.
2. Open the Heroku dashboard and select the appropriate application.
3. Verify that the PostgreSQL add-on and required Config Vars are configured.
4. Deploy the appropriate branch using the configured Heroku deployment method.
5. Confirm the Heroku release phase completed its database migrations successfully.
6. Verify that the application starts and that Google authentication, events, and attendance work correctly.

The checked-in `Procfile` runs `bundle exec rails db:migrate` during Heroku's
release phase, before starting the new web release. This applies to Dev and
Production, including pipeline promotions. A failed migration blocks the new
release; inspect and resolve the error before retrying it.

After deployment, verify migration status. Running `db:migrate` again is safe
and normally does nothing when the release phase has already applied everything.

**Development:**

```sh
heroku run --app aiche-501-dev -- bin/rails db:migrate
heroku run --app aiche-501-dev -- bin/rails db:migrate:status:primary
```

**Production:**

```sh
heroku run --app aiche-501-prod -- bin/rails db:migrate
heroku run --app aiche-501-prod -- bin/rails db:migrate:status:primary
```

To populate reference roles and event types when necessary:

```sh
heroku run rails db:seed --app aiche-501-dev
```

Use the corresponding production application name when seeding production.

### Solid Cache and check-in rate limiting

Both Heroku apps use `RAILS_ENV=production`, including the app named Dev.
Solid Cache stores the check-in rate-limit counters in `solid_cache_entries`
in the existing Heroku Postgres database. It shares the primary Active Record
connection pool; no separate cache database or add-on is required.

Migration `20261030000000_create_solid_cache_entries` creates the table and its
indexes through normal `db:migrate`. It accepts the table previously created
manually on Dev, preserves its rows, and adds any missing indexes. An incompatible
existing table stops migration for inspection instead of replacing data. The
migration deliberately refuses database rollback so it cannot drop a table that
may have existed before the migration. Rolling back application code can leave
this additive table in place.

`db/schema.rb` includes the cache table for new development and test databases.
The old separate `db/cache_schema.rb` is no longer used. Queue and Cable settings
are unchanged; this fix only provisions Solid Cache.

For an existing local database, run these from the project directory (PowerShell
or a shell with Ruby and Bundler available):

```sh
bundle exec rails db:migrate
bundle exec rails db:migrate RAILS_ENV=test
bundle exec rspec
bundle exec rails test
bundle exec rails test:system
```

Ensure the test commands point only to a disposable local test database. Rails
test setup may rebuild that database. For a brand-new local installation, follow
the database creation instructions above before migrating. Do not use `db:reset`,
`db:drop`, or schema-loading commands to repair an existing populated database.
No seed or data backfill is needed for this cache fix.

Deploy the same commit through `dev`, `test`, and `main`; each Heroku app runs
its own release migration against its own `DATABASE_URL`. A branch named `test`
does not require `RAILS_ENV=test` on Heroku; that Rails environment is reserved
for disposable automated-test databases. After deployment,
verify a correct check-in code succeeds, an incorrect code is rejected, and the
eleventh attempt within a minute is blocked. Existing attendance must remain.

The member/event/attendance design diagram does not change. A diagram of every
physical database table can include `solid_cache_entries` as an infrastructure
table with no foreign keys to application records.

### Troubleshooting

If the deployed application returns an error, check the logs:

```sh
heroku logs --tail --app aiche-501-dev
```

For production:

```sh
heroku logs --tail --app aiche-501-prod
```

Confirm that migrations are current, required environment variables are present, and Google OAuth redirect URIs match the deployed URLs.

For detailed Google OAuth configuration and initial Officer assignment, see [Google OAuth Setup and Testing](docs/google_oauth.md).

## CI/CD

The repository contains a GitHub Actions workflow at:

```sh
.github/workflows/ci.yml
```

The workflow is configured to run automated checks, including:

- RSpec tests
- RuboCop linting
- Brakeman security analysis
- Importmap dependency auditing

GitHub Actions are currently disabled by the course organization's administrators, so the workflow cannot run until organization administrators re-enable Actions.

The checks can still be run manually using the commands in the [Tests](#tests) section.

Deployment is managed through the Heroku pipeline and associated Git branches. Development and production deployments should be verified after changes are released.

## Documentation

### Application Help Guide

The application includes a help page at `/help`, accessible through the **How to use** navigation button.

The guide contains instructions for browsing events, checking in, editing profiles, and using administrative functions.

Signed-in Officers and Presidents receive additional instructions for managing events, members, roles, attendance, and yearly reports.

### Google OAuth Setup

Detailed instructions for configuring Google sign-in on Heroku are available in:

[Google OAuth Setup and Testing](docs/google_oauth.md)

This guide covers:

- Development and production OAuth configuration
- Google Cloud callback registration
- Heroku Config Vars
- Database migrations
- Initial Officer assignment
- Manual authentication testing

### Data Model and Migrations

The application uses five primary models:

| Model | Purpose |
|---|---|
| Member | Stores user information, roles, and Google identity |
| Role | Defines Student, Member, Officer, and President access |
| Event | Stores chapter events, dates, descriptions, and statuses |
| EventType | Stores shared event categories |
| Attendance | Connects members with events and records check-ins |

Each Member references one Role, and each Event references one EventType. These references are protected by database foreign keys.

Attendance connects members and events using a unique `(member_id, event_id)` pair to prevent duplicate attendance.

The migrations preserve existing profiles, events, statuses, timestamps, and attendance records when introducing role and event-type references.

Existing members receive the Member role during the role migration. Existing event-type text is converted into shared EventType records.

Google authentication adds a unique nullable `google_uid` and optional `google_name` to Member records.

The email migration normalizes stored emails without replacing profile IDs or attendance records. If normalized emails conflict, the migration stops and reports the affected records for manual resolution.

### Database and Application Constraints

- Member emails are trimmed and lowercased.
- Role and event-type names are required and unique regardless of capitalization.
- Assigned roles and referenced event types cannot be deleted.
- Users cannot assign themselves elevated roles.
- Officer and President permissions are enforced by controller authorization, including direct HTTP requests.
- Authorization checks are implemented in `app/controllers/concerns/authentication.rb`.
- Attendance uniqueness is enforced through model validation and a database index.
- Attendance timestamps use `Attendance#created_at` and are displayed in UTC.

### Current Limitations

The application does not currently support:

- Bulk email/member import
- Changing account email or Google identity
- Event deletion
- QR-code check-in
- Financial management features

Email-only member profiles are supported. Future authorized imports can upgrade Student profiles without replacing Google IDs or attendance history.

### Additional Resources

- Ruby on Rails Guides: https://guides.rubyonrails.org/
- RSpec: https://rspec.info/
- OmniAuth Google OAuth2: https://github.com/zquestz/omniauth-google-oauth2
- Heroku Documentation: https://devcenter.heroku.com/
- Heroku Config Vars: https://devcenter.heroku.com/articles/config-vars
- Docker Documentation: https://docs.docker.com/

## Support

Users should first consult the application's **How to use** page for instructions on operating the system.

Officers and Presidents can use the administrative instructions provided in the application for member management, events, roles, and attendance.

Technical administrators should consult the Google OAuth setup guide and project administration and maintenance documentation for deployment, configuration, and troubleshooting.

For application problems or feature requests, contact the development team or submit an issue through the GitHub repository.

Issues and bug reports:

https://github.com/FA26-CSCE431-software-engineering/AICHE-501/issues

## Contact

| Contact | Role | Email |
|---|---|---|
| William Tran | Development Team | tranwilliam129@tamu.edu |
| AIChE Chapter President | Customer / Organization Contact | president.aiche@gmail.com | Development Team | 
| Jacob Coppage | Development Team | jacobcoppage@tamu.edu |
| Kade Mertins | Development Team | kademertins@tamu.edu |
| Gabriel Perez | Development Team | gabp04@tamu.edu |
| Brayden Fayomi | Development Team | braydenfayomi@tamu.edu |

Additional project coordination can be handled through the team's CSCE 431 Microsoft Teams channel.

## Credits and Acknowledgements

**Development Team:** AICHE-501, CSCE 431 Software Engineering, Texas A&M University

**Customer:** Texas A&M University American Institute of Chemical Engineers (AIChE) Chapter

## AI Use

ChatGPT (OpenAI) was used to assist with organizing and revising this README to improve clarity, structure, and completeness.

The application itself does use AI or machine learning libraries, models, or APIs.
