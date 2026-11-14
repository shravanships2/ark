# Attendance

Check-in with a selfie and location, check-out, the rules that decide late, away and early leave, and the
Attendance page where requests are approved. Sprint 3a (Home with check-in and location); Build 14 adds the
office pin and the place words (note 7); Build 15 the approvals by the CEO, the Operations manager and the
Founder (`attendance.approve`, never their own). Reports (the month day by day, the salary table) arrive in
sprint 3e.

## Routes

`attendance_routes.dart` gives `attendanceRoutes`: `/attendance`, the `AttendanceScreen` (the sidebar's
Attendance on Windows; More on the phone, for those who approve attendance or see everyone's). The router takes
it through the settings module's `settingsRoutes`, ahead of the sidebar's page being built at the same path.

## The Attendance page

- **Waiting for you**: every request waiting (coming late, leaving early, checking in away), the oldest day
  first, with who, what, the day, the reason, the place and when it was sent. A holder of `attendance.approve`
  decides another person's request: Approve and Decline on the row (Windows, Decline asks first) or a sheet with
  what each does to the day (phone). Their own request shows "Yours" and waits for another approver; the
  database refuses it anyway (`attendance_decide`: `not_allowed`; `request_not_pending` when someone decided
  first).
- **Decided this week**: Approved or Declined, when and by whom.
- **Today** (for `attendance.view_all`): each tracked person's check-in, place and check-out with a tag (On time,
  Late with the hours counted, Excused, Away waiting or approved, Not in yet); on Windows the KPI row (checked
  in, late today, waiting for you, decided today) and the table, as the Attendance board draws them.
- Without the attendance rights the page shows the person's own requests. View everything with no approve right
  reads everything with no button.

## Files

| File | What it does |
| --- | --- |
| `attendance_rules.dart` | The late and early-leave rules and the office pin, read from Settings; mirrors the database so Home can say "On time until 10:10 am" without a round trip |
| `attendance_place.dart` | `OfficePin`, `distanceMeters` (the database's sum), `PlaceHere` (at the office, away, the words a check-in reads, what is sent as `p_place`), `areaName` and `lookUpArea` (the phone's own address lookup, Android) |
| `attendance_models.dart` | `Staff`, `AttendanceDay` and `AttendanceRequest`, read from the database rows |
| `attendance_repository.dart` | Reads and actions: today's row, the streak, selfie upload, check-in and check-out with the place, requests (`requests`, `decide` with `attendance_decide`); turns database error codes into plain words; the providers (live), `attendanceRequestsProvider` |
| `attendance_requests.dart` | `AttendanceRequests`, `canDecide` (an approver, waiting, not their own), the words of a request, what Approve and Decline do, today's tags and numbers |
| `attendance_screen.dart` | The Attendance page, phone and Windows; `RequestSheet` |
| `attendance_routes.dart` | `/attendance` |
| `check_in_screen.dart` | Front camera, the place before the selfie, then location and the check-in call (`CheckInBody` is what it shows). Android only; Windows says to use the office phone |

## The rules (Settings key `attendance`)

- Office 10:00 am to 7:00 pm, Sunday off, holidays from the Holidays list. On a day off nothing counts
  late or early.
- Up to 10 minutes after 10:00 is on time. Later than that counts as 2 hours late, or the real time if
  that is longer. An approved late request excuses the day.
- Check-in needs a fresh selfie in the person's own folder (uploaded in the last 15 minutes) and the
  phone's location (the phone gives up after 20 seconds and says so). Further from the office pin than its
  radius counts as away: it is approved at once for standing approval (the installation team) or a request
  approved in advance; otherwise it becomes a request to those who approve attendance. Until the office pin is set,
  nobody counts as away.
- Check-out before 7 pm counts as early leave: approved if an early-leave request was approved,
  otherwise unapproved. Anyone still checked in at office end is checked out by the server, at the
  last place the phone was seen.
- Every new request (coming late, leaving early, away) notifies those who approve attendance. Nobody
  decides, excuses or adjusts their own attendance.
- The 3rd late day in a month sends a plain notice to the person and to those who approve attendance; from
  the 5th it is an alert to them. The office hours, the grace, the days off and these days are set in
  Settings, Office hours and holidays.

## The place (note 7)

The office pin, its radius (50 to 1000 m) and its name ("Office, Sanjay Place") are set in Settings, Office pin
(`office_set`, writing `attendance.office`). The check-in screen shows the place before the selfie: inside the
radius the office name; away, "Away, Sikandra, 2.4 km from the office", the area from the phone's own address
lookup (the `geocoding` package on Android: the placemark's sub-locality, else its locality; no paid map
service). The area goes to the database as `p_place` when the phone is not at the office; at the office
`p_place` is null and the database writes the office name. Check-out does the same (`checkOut` looks the area
up itself). Windows sends no place.

## Where the rules live

The database decides: `private.check_in`, `private.check_out`, `private.auto_check_out`,
`private.decide_request` and `private.late_day_notices`, reached through the public functions
`attendance_check_in`, `attendance_check_out`, `attendance_decide`, `attendance_excuse` and
`attendance_adjust`. These use the server's clock, so a phone with the wrong time cannot change the result.
`test/attendance_rules_test.dart` uses the same cases as `supabase/tests/run.mjs`; when a rule changes,
change both. `test/settings_people_test.dart` has the place words.

## Live

`todayProvider`, `streakProvider` and `monthProvider` watch the person's own `attendance_days`;
`teamTodayProvider` watches `attendance_days`, `attendance_requests` and `staff`; `attendanceRequestsProvider`
`attendance_requests`; `rulesProvider` the
`attendance` settings row; `meProvider` reloads when the person's own staff row changes.

## Selfies

Stored in the private `selfies` bucket at `<staff id>/<yyyy-mm-dd>.jpg`. People upload only into
their own folder; those with `attendance.view_all` can look.
