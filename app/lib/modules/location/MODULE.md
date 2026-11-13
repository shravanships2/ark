# Location trail

Testing note 46, sprint 3a, Build 15 (docs/build-15.md, 4.1 and 5.4). Only people marked as tracked
(`staff.tracked`), only from check-in to check-out, and only stops leave the phone: a stop is the person
staying within about 100 m for 5 minutes, with the arrival and the leaving time. The CEO and those who see
attendance get one "last seen" line per person and a person's day as a list of stops, not a live map. The
database keeps the stops 7 days and flags a checked-in phone that sends nothing for 20 minutes.

## Routes

| Route | Screen | What it is |
| --- | --- | --- |
| `/location` | `LastSeenScreen` | One line per tracked person: last seen when and where, In, Out or Silent (`team_last_seen`) |
| `/location/:staff?name=&day=` | `DayStopsScreen` | That person's stops on one of the last 7 days, each opening the map (`location_day`) |

Home's Team today card links to `/location` (phone) and its header does on Windows; the sidebar has Last
seen under Team for those who see it.

## Files

| File | What it does |
| --- | --- |
| `location_models.dart` | Plain Dart, tested in `test/app_day_test.dart`: `Fix`, `TrailStop`, `metersBetween`, `StopDetector` (points and confirming fixes into stops), `TrailQueue` (closed stops waiting, a split stop merged, batches), `syncDue`, `stayWords` |
| `location_trail.dart` | `LocationTrail` on the Android phone: the geolocator position stream as a foreground service with the notification "Arka is sharing your location while you are checked in", a point after about 200 m (`distanceFilter`), a confirming fix after 5 quiet minutes, the stops kept on the phone (`OfflineCache`, key `trail:<staff id>`) and sent with `location_sync` every 15 minutes with the position now, when the network returns (a resync of the live feed) and at check-out; the permission flow. `locationTrailProvider` |
| `location_repository.dart` | `location_sync`, `location_day`, `team_last_seen`; `LastSeen`, `DayStop`; the providers (they look again every 2 minutes, on a check-in or check-out and on a resync, as the stops are not in the live feed) |
| `location_screens.dart` | The two pages, `showTrailWhy` (the short why before Android's question) and `TrailNote` |
| `location_routes.dart` | The routes above |

## How it runs

- `app.dart` tells the trail who is signed in, whether they are tracked and whether they are checked in
  (`LocationTrail.update`); with no network at the start it keeps what it did today (its state is on the
  phone). Windows and the web have no trail.
- The trail starts only with Arka in front (Android starts a location service only then) and when the
  location may be used; otherwise the shell shows the short why (`showTrailWhy`) and Android's question,
  and once a day offers "Allow all the time" when only "while in use" is given (the service runs either way).
- Points: `LocationAccuracy.high`, `distanceFilter: 200`, every 60 seconds at most. A fix less sure than
  150 m is ignored. When the stream has been quiet for 5 minutes, one fix (the last known one when fresh)
  confirms the stop; a confirming fix a little further on, within 200 m of the last point, keeps the
  arrival time. A point more than 100 m away closes the stop at its time.
- Two stops at the same place with less than 10 minutes between them are one (a stray fix), if neither
  was sent. The phone names each stop with its own address lookup (`geocoding`, the sub-locality, else
  the locality); the database names it from `places` first, then a lead's site within 100 m.
- Sending: `location_sync(p_stops, p_now)` with the closed stops (at most 20 a batch) and the latest fix as
  `{lat, lng, at}`. No network: they wait and go on the next minute's tick or the resync. A refusal
  `not_checked_in` or `not_tracked` drops them (the database takes stops only while checked in).
- Check-out (Home's check-out sheet) first closes the open stop and sends what waits (8 seconds at most),
  then checks out; the trail stops when today's row says checked out, also when the server closes the day.

## Not here yet

- A mocked position (a fake GPS app) is not flagged.
- Starting again after Arka was swiped away needs Arka opened again (the database flags the silence).
