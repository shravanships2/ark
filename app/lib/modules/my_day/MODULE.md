# My Day

Everything a person has to do, in time order, for every role (spec: "My Day: every task, in time
order"), the help requests addressed to them (Ask Anjali to help), and the installation team's technical
site checks. Sprint 3c. The database decides every rule; these screens show them and call its functions.

## Wiring (done in the shared files, not here)

- `router.dart`: inside the ShellRoute, replace the `/my-day` ComingScreen route with `...myDayRoutes`
  (from `my_day_routes.dart`).
- `home_screen.dart`: put `const MyDaySummary()` (from `my_day_summary.dart`) near the top of the list.

## Routes

| Route | Screen | What it is |
| --- | --- | --- |
| `/my-day` | `MyDayScreen` | The list |
| `/my-day/site-check/:id` | `SiteCheckScreen` | One technical check, by `site_checks.id` |
| `/my-day/help/:id` | `HelpRequestScreen` | One help request, by `help_requests.id`, for the person asked |

Rows open other modules with `context.push`: `/leads/<lead id>` for lead tasks (calls, visits, quotes,
assigning a visit), `/jobs/<job id>` for job tasks (steps, collections, documents, fixes, tickets).
My Day reloads when the person comes back.

## Files

| File | What it does |
| --- | --- |
| `my_day_models.dart` | `DayTask` (a `my_day` row), `HelpAsk`, `SiteCheck`, `SiteLead`, `SurveyFacts`, `JobFacts`, `CallLine`, and the words for every stored key. Plain Dart |
| `my_day_time.dart` | `OfficeTime`: every time in Asia/Kolkata whatever the device is set to; "10:15 am", "Mon 2 Nov", "25 min late", the time column |
| `my_day_sections.dart` | The rules worked out from the clock: sections, order, counts, filters, what is next, which tasks Done may close, where a tap goes. Plain Dart, tested in `test/my_day_test.dart` |
| `my_day_repository.dart` | Reads and actions, the providers, and the error codes in plain words |
| `my_day_screen.dart` | My Day: summary card, filters, sections, rows |
| `my_day_rows.dart` | A task row, a help request row, a waiting call row |
| `task_done_sheet.dart` | Done with what happened, for the tasks that close from My Day |
| `help_request_screen.dart` | Answering a help request |
| `site_check_screen.dart` | The technical check and its result; moving its time |
| `my_day_summary.dart` | `MyDaySummary` for Home |
| `my_day_widgets.dart` | Small pieces shared by these screens (tiles, labels, chips, segmented control, date and time pickers in office time) |

## What each screen calls

| Screen | Reads | Functions |
| --- | --- | --- |
| My Day, Home summary | `my_day()`; `help_requests` (the requests on the list, and the open ones on paused leads); `job_list` (area, stage); `staff` (names) | `task_done(p_task, p_outcome)` |
| Technical check | `site_checks`, `leads` (row security gives the installer the lead of his check only), the latest `surveys` row, `staff` | `site_check_move(p_check, p_check_at, p_reason)`, `site_check_record(p_check, p_result, p_changes, p_note, p_new_at, p_lat, p_lng)` |
| Help request | `help_requests`, `leads`, `timeline` (the lead's calls), `staff`, and `staff_roles(roles(rights))` for who can take a lead | `help_close(p_request, p_outcome, p_note, p_next_at, p_to, p_until)` |

## The rules on screen

- Sections, in order: Help requests, Late (oldest first), Now (due within the hour), Later today,
  Tomorrow, the calls that wait while a helper tries ("Anjali is trying"), Done today. Inside a section:
  by due time, the stronger lead first at the same time, then the database's `sort_order`. This is the
  database's `my_day` order with today split in two; the screen works it out again every minute so a task
  turns late on time, and reloads every five minutes and on pull or the refresh button.
- "To do" counts help requests, late, now and later today; tomorrow and waiting calls are not counted.
- A visit still to assign sits under today from the moment it is booked, with its deadline.
- Done shows only where `task_done` closes the task. Calls, help requests, booked visits, assigning a
  visit, technical checks, job steps, collections and service tickets close through their own action
  (SCHEMA.md, Things to know 6), so their rows open the page where that action is. Refund tasks also go
  to the job page: marking the refund paid there closes them.
- Technical check: Feasible (note optional), Feasible with changes (what has to change: picks and his
  words), Not feasible (the reason), Couldn't check (the reason and a new date and time; it stays open).
  Saving takes the phone's place (Android, up to 20 seconds; it saves without it if none comes). The
  installer moves the time only with a reason.
- Help request: Reached, back to the owner (what the customer said and his next call); Reached, wants the
  office or someone else (she keeps it, or gives it to an executive); Reached, decides later (until a
  date) or not interested (the reason); Not reached yet (log the call on the lead page; it stays open);
  Not reached after 3 days (Not reachable). A help request on a job closes as Done.

## Not here yet

- Result missing, Quiet leads and the "Ask Anjali?" suggestion: they need the IVR call log and the
  follow-up cadence (later sprints).
- Waiting on others for Anjali, and following someone else's My Day (`my_day(p_staff)` with
  `team.follow`).
- Photos on a technical check: the survey photos and result photos open once Drive is connected.
- Calling from the row: the call buttons and the outcome sheet live on the lead page.
