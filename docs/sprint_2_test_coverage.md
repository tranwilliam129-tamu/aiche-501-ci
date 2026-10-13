# Sprint 2 test coverage

Run the complete suite with detailed output:

```sh
bundle exec rspec
```

The documentation formatter in `.rspec` prints every example under its feature
and context. Relevant existing examples are labeled with the story ID and
`Sunny day` or `Rainy day`. Unlabeled examples still run in the same command.
Only descriptions and output settings changed; no examples or assertions were
added, removed, or skipped.

Sunny day means an allowed action succeeds with supported input. Rainy day
means invalid input, no results or missing data, denied access, or a failure is
handled safely. A rainy-day test should **pass** when the app handles that
condition correctly. Some existing examples check both success and a safeguard;
their label describes the main scenario without splitting the test.

## Story checklist

These are representative existing examples; the labeled files include additional
cases. The mapping uses the story titles from the Sprint 2 board, rather than a
review of acceptance criteria that were not supplied.

| Story | Existing sunny-day example | Existing rainy-day example | Pair present? |
| --- | --- | --- | --- |
| **A5T-15: Google Sign-In** | `creates a Student session from Google without trusting submitted roles or profile data` in [sessions_spec.rb](../spec/requests/sessions_spec.rb) | `handles access_denied without signing in or displaying provider details` in the same file (also runs for invalid credentials and CSRF failures) | Yes |
| **A5T-7: Search for Member Profiles** | `finds the matching profile for "ale"` in [member_search_spec.rb](../spec/requests/member_search_spec.rb) (also runs for capitalization and reordered name parts) | `explains when no names match and offers a way to clear the search` in the same file | Yes |
| **A5T-8: View Total Events** | `defaults to the current calendar year and provides a GET year filter` in [event_summaries_spec.rb](../spec/requests/event_summaries_spec.rb) | `recovers gracefully from an invalid year of "2026extra"` in the same file (also runs for other invalid years) | Yes |
| **A5T-16: Edit Member Profile** | `shows the current values on the edit form and saves profile details` in [profiles_spec.rb](../spec/requests/profiles_spec.rb) | `preserves submitted values and reports validation errors without partially saving` in the same file | Yes |
| **A5T-17: Dropdown Menu for Event Type** | `lists saved categories, selects the current type, and shows it on event pages` in [events_spec.rb](../spec/requests/events_spec.rb) | `rejects an invalid category ID of "invalid" without saving edits` in the same file (also runs for blank, nil, and nonexistent IDs) | Yes |
| **A5T-20: Update Documentation** | No existing automated example found | No existing automated example found | **Missing both; no tests added** |

The profile validation example uses a legacy invalid email to trigger a failed
save. Blank name, major, and classification fields are allowed by the current
application and are covered as a successful edit.

A5T-20 has written material in [README.md](../README.md) and the
[Google OAuth setup guide](google_oauth.md), including a manual checklist. That
material is not an automated sunny/rainy test pair and does not prove a manual
review was performed. Both automated cases remain a gap for this story.

## Where the labels are

| Story | Labeled existing specs |
| --- | --- |
| A5T-15 | All examples in [sessions](../spec/requests/sessions_spec.rb), [OAuth protection](../spec/requests/oauth_protection_spec.rb), [Google sign-in service](../spec/services/google_sign_in_spec.rb), and [Google identity migration](../spec/migrations/google_identity_spec.rb); email and Google identity examples in the [Member model](../spec/models/member_spec.rb) |
| A5T-7 | All examples in [member search](../spec/requests/member_search_spec.rb) |
| A5T-8 | All examples in [event summaries](../spec/requests/event_summaries_spec.rb) |
| A5T-16 | All examples in [profiles](../spec/requests/profiles_spec.rb) |
| A5T-17 | Category selection and validation examples in [events](../spec/requests/events_spec.rb); all examples in [event type management](../spec/requests/event_types_spec.rb) and the [EventType model](../spec/models/event_type_spec.rb); category integrity examples in the [Event model](../spec/models/event_spec.rb) |
| A5T-20 | None |

Shared foundation tests and other features remain part of the full suite.
The labels are readable example descriptions, so RSpec's `--example` option can
select them without adding a custom formatter or runner.

## Optional focused runs

Use the unfiltered command above when all tests should be included. These commands
intentionally select smaller sets for reviewing a particular story or scenario:

```sh
# Every labeled Sprint 2 example
bundle exec rspec --example 'A5T-'

# One story, both sunny and rainy
bundle exec rspec --example 'A5T-15'

# Only that story's rainy-day examples
bundle exec rspec --example 'A5T-15.*Rainy day'

# List the entire suite without executing the examples
bundle exec rspec --dry-run
```

Replace `A5T-15` with another story ID as needed. A focused run for `A5T-20`
currently selects zero examples; that is missing coverage, not a passing story.

From Windows, the equivalent full run in the current course container is:

```powershell
docker exec -w /csce431/AICHE-501 sleepy_lewin bundle exec rspec
```

Substitute your container name if it differs. CI already invokes
`bundle exec rspec`, so it uses the same detailed output automatically.
