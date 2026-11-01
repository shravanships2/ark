# Attendance

Check-in with a selfie and location, check-out, and the rules that decide late, away and early leave.
Sprint 3a (Home with check-in and location). Reports and the Settings screen arrive in sprint 3e.

## Files

| File | What it does |
| --- | --- |
| `attendance_rules.dart` | The late and early-leave rules, read from Settings; mirrors the database so Home can say "On time until 10:10 am" without a round trip |
| `attendance_models.dart` | `Staff` and `AttendanceDay`, read from the database rows |
| `attendance_repository.dart` | Reads and actions: today's row, the streak, selfie upload, check-in, check-out, requests; turns database error codes into plain words |
| `check_in_screen.dart` | Front camera, then location, then the check-in call. Android only; Windows says to use the office phone |

## The rules (Settings key `attendance`)

- Office 10:00 am to 7:00 pm, Sunday off, holidays from the Holidays list. On a day off nothing counts
  late or early.
- Up to 10 minutes after 10:00 is on time. Later than that counts as 2 hours late, or the real time if
  that is longer. An approved late request excuses the day.
- Check-in needs a fresh selfie in the person's own folder (uploaded in the last 15 minutes) and the
  phone's location (the phone gives up after 20 seconds and says so). Far from the office pin counts
  as away: it is approved at once for standing approval (the installation team) or a request approved
  in advance; otherwise it becomes a request that goes to Shravan. Until the office pin is set,
  nobody counts as away.
- Check-out before 7 pm counts as early leave: approved if an early-leave request was approved,
  otherwise unapproved. Anyone still checked in at office end is checked out by the server, at the
  last place the phone was seen (the job runs hourly from 7 pm to 11 pm, so a later office end works).
- Every new request (coming late, leaving early, away) notifies those who approve attendance. Nobody
  decides, excuses or adjusts their own attendance.
- The 3rd late day in a month sends a plain notice to the person and to Shravan; from the 5th it is
  an alert to Shravan.

## Where the rules live

The database decides: `private.check_in`, `private.check_out`, `private.auto_check_out`,
`private.decide_request` and `private.late_day_notices` in the foundation migration, reached through
the public functions `attendance_check_in`, `attendance_check_out`, `attendance_decide`,
`attendance_excuse` and `attendance_adjust`. These use the server's clock, so a phone with the wrong
time cannot change the result. `test/attendance_rules_test.dart` uses the same cases as
`supabase/tests/run.mjs`; when a rule changes, change both.

## Selfies

Stored in the private `selfies` bucket at `<staff id>/<yyyy-mm-dd>.jpg`. People upload only into
their own folder; those with `attendance.view_all` can look. This is the interim home until the
Google Drive upload test in this sprint.
