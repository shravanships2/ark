# Location trail and live location

Testing note 46, sprint 3a, Build 15 (docs/build-15.md, 4.1 and 5.4); since Build 20, piece G, live location
(docs/attendance-leave-and-live.md, sections 2 and 3; requests R88 to R90; the boards in design/new-look/live).

Office phones of people marked as tracked (`staff.tracked`) share their location at any hour (R89): a position
every 10 minutes (Settings, `attendance.trail_minutes`), the stops while checked in (staying within about 100 m for
5 minutes), and what the phone says of itself. Those who see attendance (the CEO, the manager, the telecaller, View
everything) see the trail from check-in to check-out: Last seen as a list or a map, and a person's day with the
dotted path and the stops. Only the CEO (`location.live`, the owner role) sees what a phone sends after check-out
and, with his one switch Live location on, the phones live on the map while it is open. Kept 7 days.

## Routes

| Route | Screen | What it is |
| --- | --- | --- |
| `/location` | `LastSeenScreen` | List (`team_last_seen`) or Map (`location_latest`): the pins, the Live tag, the people under the map (LiveMap); on the PC the people and the chosen person's day beside the map (LiveWindows). `?from=more` when opened from More |
| `/location/:staff?name=&day=` | `DayStopsScreen` (live_screens.dart) | A person's day: live (LivePerson: the trail, the live tail, speed, accuracy, battery, Call, Open in Maps, the stops), silent (LiveSilent: since when, the reason, the last position), or the trail (TrailDay: Last seen, the map, the stops); the other days of the last 7 |
| `/settings/location`, `/more/settings/location` | `LiveSettingsScreen` | Live location (the CEO only), the trail's step, each office phone as Ready or Fix with its setup steps (LiveSettings) |

Home's Team today card and More link to `/location`; the sidebar has Last seen under Team for those who see it.

## Files

| File | What it does |
| --- | --- |
| `location_models.dart` | Plain Dart: `Fix`, `TrailStop`, `metersBetween`, `StopDetector`, `TrailQueue`, `syncDue`, `stayWords` (tested in `test/app_day_test.dart`) |
| `live_models.dart` | Plain Dart: `LivePin` (a pin of `location_latest`: its `PinState`, the words of its row, label and heading), `TrailPoint`, `OfficePhone`, `PhoneCheck`, `kmhWords`, `ageWords` (tested in `test/live_test.dart`) |
| `location_service.dart` | The office phone's location service (Android): `ArkaLocationTask` in its own engine (flutter_foreground_task), `TrailEngine` (when a point is due, what a call carries, what the answer changes; tested), `LocationService` (start, flush, wake), the device key, `areaAt` |
| `location_trail.dart` | `LocationTrail`, the screen's side: gives the phone's key to whoever signs in (`device_key_register`), starts the service when Android lets it, reports the phone check (`location_push` with the state), and tells the shell when to ask for the location. `locationTrailProvider` |
| `location_repository.dart` | `location_sync` (old phones), `location_day`, `team_last_seen`, and since Build 20 `device_key_register`, `location_push` (the phone check), `location_latest`, `location_trail`, `office_phones`, `live_switch`, `live_watch`, `live_unwatch`; the providers |
| `location_screens.dart` | Last seen (List and Map), `showTrailWhy` (the short why before Android's question), `TrailNote` |
| `live_screens.dart` | The map views, a person's day, Settings, Location, `LiveWatcher` (the map's two-minute request, renewed each minute while in front) |
| `location_routes.dart` | The routes above (Settings, Location rides with the settings routes) |

The map is `ArkaMap` in `core/ui/map.dart` (flutter_map with OpenStreetMap's tiles, the credit in the corner; tests
draw a plain sketch), and the pin is `ArkaPin` with `ArkaPinLook`.

## How the service runs

- Android only. `app.dart` tells `LocationTrail` who is signed in and whether they are tracked; for a tracked person
  it makes the phone's key once (64 hex characters, kept on the phone in the plugin's store; never in the code or a
  doc), gives it to the person with `device_key_register` (the database keeps only its SHA-256), and starts the
  service. Signing out leaves it running: the phone stays an office phone.
- The service has a notice the whole time: "Arka is sharing this office phone's location". A swipe from the recent
  apps does not stop it (`stopWithTask` false, the plugin's restart alarm); it starts after a restart of the phone
  and after an update (`autoRunOnBoot`, `autoRunOnMyPackageReplaced`), and when Android closed it for memory.
- Each minute: a confirming fix for the stops when due, the 10-minute point when due (the stream's last position
  when fresh, else a new fix; with the battery level and Android's mocked flag), the area names of new stops, and
  one call to `location_push` signed with the key (an HTTP call to the API with the publishable key, no session),
  carrying what waits (at most 300 points and 20 stops) and the phone check when it changed or every 30 minutes.
  No network: everything waits on the phone (kept between starts) and goes with the next call.
- The answer says the trail's step, whether the person is checked in (the stops run only then; the open stop closes
  when the check-out is seen, and the database cuts it at the check-out), and whether the CEO's map watches it.
  Watched: the highest accuracy, a position every 5 s moving and every 30 s still, sent as the live position (not
  kept). Not watched: the checked-in setting as before, or a lighter one after hours.
- A wrong or ended key (`not_allowed`: the person signed in on another phone) or `not_tracked` stops the service;
  Arka gives the key again when it is opened there.
- Wakes: the server function `push` sends a data push (`live_wake`) when the CEO's map opens and a phone is quiet,
  and for any tracked phone quiet for 15 minutes. `push_service.dart` handles it in the background
  (`arkaPushInBackground`) and in front: the running service sends at once, a stopped one starts.
- Before a check-out Home asks the service to send what waits (`LocationService.flush`).

## Not here

- Google Maps location sharing, which Bharat may use until the office phones are set up, is outside Arka.
- A phone force stopped in its Settings cannot be woken by any app: the map says Silent since, and the CEO gets one
  notice a day in office hours.
