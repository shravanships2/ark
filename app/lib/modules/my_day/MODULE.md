# My Day

Everything a person has to do, in time order, for every role (spec: "My Day: every task, in time
order"), the help requests addressed to them (Ask Anjali to help), and the installation team's technical
site checks. Sprint 3c, reworked in Build 14 (docs/build-14.md, 5.3). The database decides every rule;
these screens show them and call its functions.

## Routes

| Route | Screen | What it is |
| --- | --- | --- |
| `/my-day` | `MyDayScreen` | The list (boards MyDay and MyDayExec) |
| `/my-day/of/:staff?name=` | `MyDayScreen(staffId:)` | Someone else's day, read only, for `tasks.watch` (and `leads.all`) |
| `/my-day/site-check/:id` | `SiteCheckScreen` | One technical check, by `site_checks.id` |
| `/my-day/help/:id` | `HelpRequestScreen` | One help request, by `help_requests.id`, for the person asked |

Rows open other modules with `context.push`: `/leads/<lead id>` for lead tasks, `/jobs/<job id>` for job
tasks, `/calls/to-log` for the calls waiting for their outcome (the calls module).

## Files

| File | What it does |
| --- | --- |
| `my_day_models.dart` | `DayTask` (a `my_day` row, with Build 14's `action`, cadence step, `tries`, `cover_for`, `can_open`, `source`), `HelpAsk`, `SiteCheck`, `SiteLead`, `SurveyFacts`, `JobFacts`, `CallLine`, and the words for every stored key. Plain Dart |
| `my_day_time.dart` | `OfficeTime`: every time in Asia/Kolkata whatever the device is set to |
| `my_day_sections.dart` | The rules worked out from the clock: sections (with the covering group), the boards' Today group, counts, filters, what is next, which tasks Done may close, where a tap goes; the words on a row: the Lead or Job tag (note 12), the title without what the tag says, the details, the one line of a job task that cannot open. Plain Dart, tested in `test/my_day_test.dart` and `test/calls_day_test.dart` |
| `my_day_repository.dart` | Reads and actions; the providers, all live (`watchLive`); your rights from roles and as a person (`dayRightsProvider`); the sales team a watcher may open; the error codes in plain words |
| `my_day_screen.dart` | My Day on the phone and on Windows: summary, filters, the calls to log row, the groups, the sales team's days |
| `my_day_rows.dart` | A task row (icon tile by action, tag, lead score, payment, call button), the one line row, a help request row, a waiting call row |
| `task_done_sheet.dart` | Done with what happened, for the tasks that close from My Day |
| `help_request_screen.dart` | Answering a help request |
| `site_check_screen.dart` | The technical check and its result; moving its time |
| `my_day_summary.dart` | `MyDaySummary`, an older summary for Home (Home draws its own now) |
| `my_day_widgets.dart` | Small pieces the help request and technical check screens share |

## What each screen calls

| Screen | Reads | Functions |
| --- | --- | --- |
| My Day, Home | `my_day(p_staff)`; `help_requests`; `job_list` (area, stage); `staff` (names); `staff_rights` (your person rights); `my_calls_to_log()` and `my_lead_phones()` (calls module) | `task_done(p_task, p_outcome)` |
| Technical check | `site_checks`, `leads`, the latest `surveys` row, `staff` | `site_check_move`, `site_check_record` |
| Help request | `help_requests`, `leads`, `timeline` (the lead's calls), `staff`, `staff_roles(roles(rights))` | `help_close` |

## The rules on screen

- Groups, in order: Calls to log (one row), Help requests, Late (oldest first), Today (due within the
  hour says "Now" on its row), Cover calls for <name> (leave, late and asked covers since Build 20, one group per person), Tomorrow,
  the calls that wait while a helper tries ("Anjali is trying"), Done today. Inside a group: by due time,
  the stronger lead first at the same time, then the database's `sort_order`.
- Live: `myDayProvider` and `dayOfProvider` reload on a change to their tasks, leads, jobs, help
  requests, visits, checks, call records and notifications on any phone or PC (notes 11 and 14). The
  minute tick only moves the times; pull to refresh and Refresh send a resync (`liveHubProvider`).
- "To do" counts help requests, late, today and covered tasks; tomorrow and waiting calls are not counted.
- Each task carries a tag: Lead with the name, or Job with the job number (note 12); its title drops what
  the tag says. The icon tile follows the action (docs/build-14.md, 6.6).
- On the phone a call to make has the round call button: it dials through `CallTracker`, so the outcome
  sheet opens after the call.
- A watcher's view of someone's day is read only; a job task whose job they cannot open (`can_open`
  false) is one line and opens nothing.
- Done shows only where `task_done` closes the task (SCHEMA.md, Things to know 6).

## Not here yet

- Result missing beyond the calls to log, Quiet leads and the "Ask Anjali?" suggestion of the boards.
- Waiting on others for Anjali (the MyDay board's last group).
- Photos on a technical check.

## Build 18 (solution section 21)

- `my_day_repository.dart` puts `due_first` and `waits_on` on each open lead task's row (my_day leaves them out);
  a row late after a move says "Late since" its first due day, and a follow-up waiting on our side says so and is
  not late.
- `spot_checks.dart`: the spot checks waiting for the signed-in person (`spot_checks_open`, live on
  `spot_checks`), a group on My Day (phone) and a card on the side (PC); the sheet calls the customer and records
  Confirmed, Nobody came or called, Not happy or Not reached (`spot_check_done`).
