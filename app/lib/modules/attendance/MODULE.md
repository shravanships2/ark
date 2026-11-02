# Attendance

Check-in with a selfie and location, check-out, and the rules that decide late, away and early leave.
Sprint 3a (Home with check-in and location); Build 14 adds the office pin and the place words (note 7).
Reports arrive in sprint 3e.

## Files

| File | What it does |
| --- | --- |
| `attendance_rules.dart` | The late and early-leave rules and the office pin, read from Settings; mirrors the database so Home can say "On time until 10:10 am" without a round trip |
| `attendance_place.dart` | `OfficePin`, `distanceMeters` (the database's sum), `PlaceHere` (at the office, away, the words a check-in reads, what is sent as `p_place`), `areaName` and `lookUpArea` (the phone's own address lookup, Android) |
| `attendance_models.dart` | `Staff` and `AttendanceDay`, read from the database rows |
| `attendance_repository.dart` | Reads and actions: today's row, the streak, selfie upload, check-in and check-out with the place, requests; turns database error codes into plain words; the providers (live) |
| `check_in_screen.dart` | Front camera, the place before the selfie, then location and the check-in call (`CheckInBody` is what it shows). Android only; Windows says to use the office phone |

## The rules (Settings key `attendance`)

- Office 10:00 am to 7:00 pm, Sunday off, holidays from the Holidays list. On a day off nothing counts
  late or early.
- Up to 10 minutes after 10:00 is on time. Later than that counts as 2 hours late, or the real time if
  that is longer. An approved late request excuses the day.
- Check-in needs a fresh selfie in the person's own folder (uploaded in the last 15 minutes) and the
  phone's location (the phone gives up after 20 seconds and says so). Further from the office pin than its
  radius counts as away: it is approved at once for standing approval (the installation team) or a request
  approved in advance; otherwise it becomes a request that goes to Shravan. Until the office pin is set,
  nobody counts as away.
- Check-out before 7 pm counts as early leave: approved if an early-leave request was approved,
  otherwise unapproved. Anyone still checked in at office end is checked out by the server, at the
  last place the phone was seen.
- Every new request (coming late, leaving early, away) notifies those who approve attendance. Nobody
  decides, excuses or adjusts their own attendance.
- The 3rd late day in a month sends a plain notice to the person and to Shravan; from the 5th it is
  an alert to Shravan.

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
`teamTodayProvider` watches `attendance_days`, `attendance_requests` and `staff`; `rulesProvider` the
`attendance` settings row; `meProvider` reloads when the person's own staff row changes.

## Selfies

Stored in the private `selfies` bucket at `<staff id>/<yyyy-mm-dd>.jpg`. People upload only into
their own folder; those with `attendance.view_all` can look.
