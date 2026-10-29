# Google sign-in setup and testing

These are operator instructions for a later release. No Heroku configuration,
remote database, deployment, or Git push is performed by this implementation.

## Google configuration

Create a **Web application** OAuth client for each environment in the
[Google Cloud console](https://console.cloud.google.com/auth/clients). Separate
Google projects for development and production let you manage consent publishing
and test users independently. Do not use a desktop, Android, or iOS client.

Configure Google Auth Platform branding (application name, support email and
developer contact), audience, and data access. Use External audience if people
outside your Google Workspace organization need access; Internal is appropriate
only when every intended user belongs to that organization. For a project in
Testing, add your testers under Audience / Test users. For general production
use, publish the consent configuration and satisfy any verification/branding
requirements shown by Google. Use your real homepage/privacy-policy URLs where
the console requires them. Only `openid`, `email`, and `profile` are requested;
the app does not request Gmail/Drive access or offline access.

Register these **Authorized redirect URIs** exactly, with HTTPS and no trailing
slash after `callback` (public hostnames read from Heroku on 2026-10-08):

| OAuth client | Authorized redirect URI |
| --- | --- |
| Development | `https://aiche-501-dev-4dffe874da33.herokuapp.com/auth/google_oauth2/callback` |
| Production | `https://aiche-501-prod-23b65f7d818e.herokuapp.com/auth/google_oauth2/callback` |

This is a server-side OAuth authorization-code flow. Authorized JavaScript
origins are not needed. No Google client secret belongs in browser code.
If you later access the app on a custom domain, register that domain's complete
HTTPS callback URL in the corresponding client as well. Verify changed app
URLs with:

```sh
heroku apps:info --app aiche-501-dev
heroku apps:info --app aiche-501-prod
```

The app starts login using a CSRF-protected `POST /auth/google_oauth2`.
Google returns to `GET /auth/google_oauth2/callback`; failures go to
`GET /auth/failure`. App logout uses `DELETE /sign_out` with a Rails CSRF token.
The middleware computes the callback from the current request's host and scheme.
Existing production `assume_ssl` and `force_ssl` settings support Heroku's HTTPS
proxy. There is no shared hardcoded callback or callback environment variable.

See Google's [web-server OAuth guide](https://developers.google.com/identity/protocols/oauth2/web-server)
and [production branding guidance](https://developers.google.com/identity/protocols/oauth2/production-readiness/brand-verification).

## Heroku Config Vars

In each app's **Settings → Config Vars**, set its own client pair:

| App | `GOOGLE_CLIENT_ID` | `GOOGLE_CLIENT_SECRET` |
| --- | --- | --- |
| `aiche-501-dev` | Development Web client ID | Development Web client secret |
| `aiche-501-prod` | Production Web client ID | Production Web client secret |

Use the Dashboard to avoid putting secrets in shell history. Alternatively, these
are CLI templates; replace every angle-bracket placeholder with the corresponding
private value locally, never in a committed file:

```sh
heroku config:set --app aiche-501-dev GOOGLE_CLIENT_ID="<DEV_CLIENT_ID>" GOOGLE_CLIENT_SECRET="<DEV_CLIENT_SECRET>"
heroku config:set --app aiche-501-prod GOOGLE_CLIENT_ID="<PROD_CLIENT_ID>" GOOGLE_CLIENT_SECRET="<PROD_CLIENT_SECRET>"
```

Keep the existing `DATABASE_URL` and Rails session/encryption secret configuration
(`SECRET_KEY_BASE`, or the established encrypted-credentials configuration).
Both Heroku apps should run Rails in **production** mode, including the app named
`aiche-501-dev`. Keep `SEED_DEMO_DATA` unset or false. No additional OAuth Config
Vars are required. Config Var changes restart the affected app; see
[Heroku's configuration documentation](https://devcenter.heroku.com/articles/config-vars).

If either Google variable is blank or absent at boot, the app still runs, displays
**Google login is unavailable**, and keeps protected actions locked. Local Google
login setup is optional and is not required for the automated tests.

## Database preparation for the later release

After the code is released to each app, run the commands for that app. The migration
adds `members.google_uid` and `members.google_name`, preserves IDs, roles, other
profile details, timestamps, and attendance, and normalizes emails in place.
Existing nullable profile fields remain nullable. Seeds ensure the original
`student`, `member`, `officer`, and `president` roles exist.

```sh
heroku run --app aiche-501-dev -- bin/rails db:migrate
heroku run --app aiche-501-dev -- bin/rails db:seed

heroku run --app aiche-501-prod -- bin/rails db:migrate
heroku run --app aiche-501-prod -- bin/rails db:seed
```

Do not run `db:reset` or `db:schema:load` on these existing databases. If migration
reports normalized-email collisions, it aborts before changing data and lists the
member ID groups. An authorized operator must investigate and resolve those
conflicting addresses explicitly while preserving the correct profiles and
attendance; then rerun `db:migrate`. No automatic merging occurs. Rolling back
this migration removes Google identity fields but does not undo email normalization
or delete profiles/attendance. Rollback therefore removes login links and should
not be used casually after users have signed in.

## Initial Officer access

1. After configuration and release, sign in to the development app with your own
   Google account. A new account is **Student** (the existing non-member role).
2. An authorized Heroku collaborator opens a Rails console for that app:

   ```sh
   heroku run --app aiche-501-dev -- bin/rails console
   ```

3. Find your exact profile and inspect it before changing anything:

   ```ruby
   person = Member.find_by!(email: "your-actual-google-email@example.com")
   [person.id, person.email, person.full_name, person.google_uid, person.role.name]
   ```

   Confirm that it is your own profile and its `google_uid` is present. If the
   existing role is already `officer` or `president`, no change is necessary.
   Otherwise, after that check, explicitly assign the existing role:

   ```ruby
   raise "Sign in with Google first" if person.google_uid.blank?
   person.update!(role: Role.find_by!(name: "officer"))
   person.reload.role.name
   ```

4. Refresh the page. Authorization reads the stored role on every request.
   To repeat this on production, sign in there first and open a separate console:

   ```sh
   heroku run --app aiche-501-prod -- bin/rails console
   ```

   Inspect that app's profile and repeat the guarded assignment only if approved
   for that account. The two databases and role assignments are independent.

Never expose this console operation as a public endpoint or let an email-domain
allowlist grant roles. Officers/Presidents can manage other people's roles using
the existing member-management pages; nobody can change their own role there.
To remove temporary testing access, use the console to restore the role you
recorded before testing (usually `student` for a new test account).

## Account-linking policy and future work

- Lookup always uses the stable, unique Google `sub` stored as `google_uid` first.
  Later changes to Google's email/name do not overwrite an existing profile or
  move a login to someone else's record. No Google access/refresh token is stored.
- On first login, only a verified email from Google's server-side userinfo can be
  used. Auto-linking an existing profile additionally requires `@gmail.com` or a
  nonempty Google `hd` claim. A domain parsed from the email is insufficient.
  This follows [Google's email-ownership guidance](https://developers.google.com/identity/gsi/web/guides/verify-google-id-token).
- A verified third-party Google email may create a new **Student** profile, but
  cannot automatically claim a matching existing profile. If such a match exists,
  login fails safely and the user is told to seek help. Linking it requires an
  independently verified, authorized reconciliation process; this release does
  not provide a public override or that future workflow.
- Google UID uniqueness, email normalization/uniqueness, row locks during linking,
  and bounded retries prevent duplicate or conflicting links. Name fields are
  filled only if missing; existing role, name, major, classification, and attendance
  remain intact. No placeholder values or profile-completion requirements are added.
- A future authorized import can create email-only **Member** profiles or upgrade
  existing **Student** profiles without replacing their IDs/Google links/attendance.
  For third-party email matches, it must account for the ownership limitation above.
  Import remains future work. Signed-in users can edit their own name, major,
  and classification through **My profile**; Officers and Presidents can edit
  those details on other profiles. These forms cannot change email, Google identity,
  or roles, and profile completion remains optional.

## Manual checklist

Run first on development, then repeat the essentials on production after its
separately approved release/configuration:

- In a private browser window, browse Home/Events without logging in. Directory,
  attendee details, event editing, role changes, and check-in must require the
  appropriate login/role. `/role` must return 404.
- Click **Sign in with Google**. Confirm it returns to the same app, creates one
  Student profile, shows your name, and permits check-in with incomplete fields
  using the event code shared by an officer. Repeat check-in to confirm the
  already-checked-in message.
- Sign out, sign in again, and confirm the same profile and attendance remain.
  No new account should be created.
- On development, have an officer create an email-only Member profile for an
  unused tester's Gmail or Google-hosted organization email. Add an attendance
  record, then have that tester sign in. Confirm the profile ID, role, and record
  remain unchanged. Unverified/third-party matches and conflicting Google IDs
  must not gain access to an existing account.
- Cancel Google consent/account selection; the app should show a friendly failure
  when Google returns an error, without creating an account. Closing Google's tab
  simply leaves login unfinished.
- As Student/Member, try officer URLs and direct requests. They must fail. Submitted
  roles or a different person's email/member ID must not grant access or redirect
  self-check-in to someone else.
- After console promotion, confirm event/member/type management and **Add attendance
  for another person** work. Confirm changing your own role is blocked. Remove
  temporary access and verify the next request loses officer privileges.
- On an event page, enter a code under **Event check-in code** and select **Save
  check-in code** as an Officer or President. Refresh and confirm the saved code
  remains visible and the self check-in form is now available. Confirm
  Students and Members cannot view or manage the saved code. Missing, wrong, and
  other-event codes must not create attendance. Replace the code and verify that
  the old code stops working, the new code works, and previous attendance remains.
  Manual attendance additions and removals should still work without a code.
- Sign out and verify officer pages and check-in are protected again. Google itself
  remains signed in; the next login still offers account selection.
- With no Google credentials locally, boot the app and verify the unavailable
  message and protected actions. Do not remove production credentials just to test.

Automated checks: `bundle exec rspec`, `bin/rubocop`, `bin/brakeman --no-pager`,
`bin/importmap audit`, `bin/rails db:test:prepare test test:system` in test mode,
and `bin/rails zeitwerk:check`. RSpec supplies dummy test credentials, uses OmniAuth
mocks or WebMock-stubbed protocol responses, and blocks external network calls.
