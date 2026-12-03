# Attendance: leave, and live location

A solution with no code, for Bharat's two questions of 1 Dec 2026, 10:56 pm (request R87, notes 140 and 141) and
his answers of 11:09 pm and 11:32 pm (requests R88 and R89, notes 142 to 150): should attendance have leave, put
by the person or by the CEO for anyone; and live location for the CEO, on a map, at no cost, working whenever he
looks.

- Status: **sections 1 to 3 are built in Build 20** (2 Dec, request R90): leave, the trail every 10 minutes, live
  location for the CEO, the office phones at any hour.
  - Section 1, leave: approved 1 Dec 2026, 11:32 pm (request R89) with its five defaults; Anjali's backup is the
    CEO.
  - Section 2, live location: his decisions of R88 and R89, and the plan that carries them out; its screens are
    in `design/new-look/live/`.
  - Section 4 (3 Dec, request R93, notes 156 and 157), after his test: the day on the map without a ring for
    every position, and a live pin that moves every few seconds. **Proposed, not approved. No code.**
- It belongs to the attendance part of the sprint (`docs/PLAN.md`, section 4).
- What exists today is read from `app/lib/modules/attendance/MODULE.md`, `app/lib/modules/location/MODULE.md`,
  `app/lib/modules/location/location_trail.dart` and `supabase/SCHEMA.md`.

## 1. Leave

Approved 1 Dec 2026, 11:32 pm (request R89, note 148): "leave yes, on me". The five defaults below stand, and
decision 5 is his own answer.

**Today.** Attendance has three requests: coming late, leaving early, and away from the office. There is no day
of leave. Someone who does not come simply has no check-in, and leave cover starts only when the person has not
checked in one hour after the office opens: the backup then takes that day's calls and WhatsApps
(`apply_cover`).

**What is missing.** A day off that is known ahead cannot be told to Arka. So the day counts as absent, cover
starts an hour late, visits stay booked on a day nobody will go, and Anjali can give a new lead to someone who
is away.

**Proposed**

| Who | Action | What happens |
| --- | --- | --- |
| Anyone | Ask for leave: from a day to a day, a full day or a half (first or second), and why as a pick (Sick, Personal, Family, Out of town) | A request to those who approve attendance (the CEO, the founder, the operations manager), like the three requests of today. Nobody approves their own |
| Those who approve attendance | Put on leave, for anyone, with the same fields | Leave at once, with no request: for the person who phones in sick |
| The person, the same morning | Ask for leave for today | Cover starts at once, without waiting for the approval, so no customer waits; the approval only decides how the day counts (Leave, or Absent) |

**What an approved leave does**

- Attendance shows On leave, not absent, and nothing counts late or early on that day. A half day moves the
  office hours of that day for that person.
- Cover from the start of the day: the person's due follow-ups go to Anjali as cover calls
  (`docs/leads-visits-quotes.md`, section 25, part 3), not one hour after the office opens. Late does not count
  against the person for those days.
- Visits booked on those days are listed to the approver at the moment of approval ("2 visits on these days"),
  each with Move or Give to.
- The name carries On leave, with the last day, wherever a person is picked (Give a lead, Give to, the team's
  day). Picking them still works, after one warning.
- Anjali's own leave: new leads and first calls go to her backup for those days. Who that is must be set in
  People.
- A count of leave days for each person and month in the attendance view. No leave balance and no paid or unpaid
  leave: salaries are not in Arka.

**Decided: the defaults stand (R89)**

| # | Decision | Default |
| --- | --- | --- |
| 1 | Who can put anyone on leave at once | Those who approve attendance today |
| 2 | Half days | Yes: first half or second half |
| 3 | The reasons | Sick, Personal, Family, Out of town |
| 4 | How far ahead a request can be made, and how long a leave can be | Any day from today on; up to 15 days in one request |
| 5 | Anjali's backup when she is on leave | The CEO, until a second telecaller joins (his answer, R89) |

## 2. Live location

Rewritten on 1 Dec 2026, 11:30 pm after his answer of 11:09 pm (request R88, notes 142 to 146). The plan of
R87 (live for one person for a period, switched on person by person) is replaced by this one. Changed again at
11:50 pm after his answer of 11:32 pm (request R89, notes 147 to 150): the trail every 10 minutes, office phones
tracked at any hour, and the screens drawn.

**What he decided**

| # | Decided |
| --- | --- |
| 1 | Only the CEO sees live location, for now |
| 2 | One switch, Live location, in his Settings. Off for now |
| 3 | Nothing to switch in the staff's Arka. The team knows by company policy that office phones are tracked, so nothing is hidden |
| 4 | Live must work whenever he looks, also after Arka was swiped away |
| 5 | On a map, at no cost, fast and accurate |
| 6 | The telecaller, the manager and he keep the trail: where each tracked person was, every 10 minutes (he first said 5, then set 10 at R89) |
| 7 | Office phones are tracked at any hour, 24x7: an office phone must be findable if it is lost or taken (R89) |

**Two levels**

| | The trail | Live |
| --- | --- | --- |
| Who sees it | Those who see attendance, as today: the CEO, the manager, the telecaller | The CEO only: a right of its own, `location.live` |
| What it shows | Last seen, at most 10 minutes old; the day's stops; the day's path | The position now, moving on the map, with its age ("4 s ago"), its accuracy as a circle, and the speed |
| When | From check-in to check-out. After check-out the phone still sends a position every 10 minutes, and only the CEO sees those | Only with the switch on, and only while his map is open, at any hour |
| Kept | 7 days, as today | Not kept: only the newest position of each person |

**The trail: today, and the one change.** Today the phone sends a stop when it ends (a stop is staying within
about 100 m for 5 minutes) and otherwise one position every 15 minutes. So Last seen can be 15 minutes old, a
phone shows Silent only after 20 minutes, and the road between two stops is not shown. Decided (R89): one
position every 10 minutes, a number in his Settings. Last seen is then at most 10 minutes old, and the day has a
path between its stops, drawn dotted because the road between two positions is not known. Silent stays at 20
minutes, which is two positions missed. The list of stops stays as it is. Each position also carries the phone's
battery level: a dying phone explains a silence.

**His side: the switch and the map**

- Settings, Live location: on or off. Only he sees the row. Off: no phone ever sends live, and the map shows the
  trail only.
- On: the map, on the phone and the PC, shows every tracked person who is checked in. It opens at once with the
  last positions, then each pin turns live within seconds.
- A pin: the name, the age of the position, the accuracy circle. Tap: today's path and stops, Call, Open in Maps.
- Phones send live positions only while his map is in front of him: the map renews a 2-minute request every
  minute. He closes it, or leaves it behind another window, and the phones fall back to the trail by themselves.
  So the battery cost comes only while he looks.
- A quiet phone shows "Silent since 3:10 pm" at its last position, with the reason when the phone could tell
  it: Location off, Permission removed, No network.
- After check-out the same map shows the office phones with Checked out and the time. Only he sees them.

**The staff's side**

- No switch and no page: nothing in Arka turns tracking on or off.
- What Android always shows, and no app may hide: the standing notice of the location service while it runs,
  and the location mark in the status bar. With tracking at any hour the notice stays day and night, so its words
  change from "Arka is sharing your location while you are checked in" to "Arka is sharing this office phone's
  location". The words are the same whether he is looking or not.
- The rule stays in writing, signed once by each tracked person, and it says plainly that the office phone is
  tracked at any hour, at home and on Sundays too (R89). That is his company policy; this document is not legal
  advice.

**How it keeps working after a swipe**

Today the location runs inside the part of Arka that draws the screen, so a swipe from the recent apps stops it
until Arka is opened again. Four layers change that:

| Layer | What it does |
| --- | --- |
| 1. A service of its own | Location, the waiting positions and the sending move into a background service that does not need Arka's screen. On Android as Google ships it, a swipe does not stop such a service |
| 2. It starts again by itself | Android restarts it when it was closed for memory. It starts after the phone restarts and after an Arka update. A check every 15 minutes starts it when it is not running |
| 3. He wakes it | When his map opens and a phone is quiet, the server sends that phone a high-priority push. Android lets an app start its location service from such a push |
| 4. Each phone is set up once | Location: Allow all the time. Battery: no restrictions. On Xiaomi, Redmi, Poco, Oppo, Vivo and Realme also: Autostart on, and Arka locked in the recent apps. About 5 minutes a phone, once |

Checked on the web on 1 Dec 2026:

- A service may be started from the background after a high-priority Firebase push (for a short moment) and
  when battery optimisation is off for the app; a location service started that way reads the location only
  with Allow all the time (https://developer.android.com/about/versions/12/foreground-services,
  https://developer.android.com/develop/background-work/services/fgs/troubleshooting).
- After a restart of the phone, Android 15 forbids some kinds of service from starting; the location kind is not
  among them (https://developer.android.com/about/versions/15/behavior-changes-15#fgs-boot-completed).
- A push does not reach an app that was force stopped
  (https://firebase.blog/posts/2024/07/understand-fcm-delivery-rates/). On Xiaomi and some other makes a swipe
  from the recent apps acts like a force stop unless Autostart is on; the settings of layer 4 are the known cure
  (https://help.pushwoosh.com/hc/en-us/articles/360028478751-Android-device-cannot-receive-push-notifications-when-an-application-is-force-stopped-killed).

**The phone check.** For each tracked person, Arka reads what Android lets an app read (location allowed all
the time, the battery setting, location on, notices allowed) and People shows Phone ready, or what is missing.
Autostart and the lock in the recent apps cannot be read by any app: they are on the setup card, done by hand
once for each phone.

**What no app can beat, and what he sees then**

| What happens on the phone | Why Arka cannot stop it | What he sees |
| --- | --- | --- |
| Force stop in the phone's Settings | Android blocks the app fully, pushes too, until Arka is opened again | Silent since, at the last position; one notice to him after 20 minutes, in office hours |
| Location turned off, or the permission taken back | No position can be read | Silent, with Location off or Permission removed |
| Phone off, flight mode, no data | Nothing can be sent; the trail's positions wait on the phone and arrive later | Silent, No network |
| A fake GPS app | Android marks such a position as mocked | Fake GPS on the pin and in the day |

So the plan is not tamper proof; it is tamper shown: silence in working hours is itself the signal. The full
lock exists in Android (a managed office phone on which Arka cannot be force stopped), but it needs a device
management product and each phone reset once; Google's own interface for it is open only to companies that sell
device management (https://developers.google.com/android/management/permissible-usage). To study only if
someone keeps killing Arka.

**Fast**

| Step | Expected |
| --- | --- |
| The map opens with the last positions | At once; at most 10 minutes old |
| The push reaches a phone that has data | A few seconds |
| The first live position | A few seconds more: the service keeps the GPS warm |
| After that | Every 5 seconds while moving, every 30 seconds while still; the map moves the moment a position arrives (the live feed) |
| A phone the push did not reach, whose service runs | Within a minute, at its next sync |

On a good network that is under 10 seconds from opening the map to a live pin. It is an expectation, to be
measured on the office phones before it is promised.

**Accurate**

- GPS together with Wi-Fi and the mobile towers, at the highest setting while live.
- In the open usually within 5 to 20 m; inside a building worse.
- Every position carries its accuracy and its time, and the map shows both, so an old or rough position never
  looks exact.

**The money (checked on 1 Dec 2026)**

| Piece | Cost | Why |
| --- | --- | --- |
| The database | None | Supabase's Free plan gives 500 MB for a project and does not count API requests (https://supabase.com/docs/pricing). Live keeps one row a person. The trail is 144 points a phone a day at any hour, deleted after 7 days: about 3,000 rows for three phones |
| The live feed | None | The Free plan includes 2 million messages a month (https://supabase.com/docs/guides/platform/manage-your-usage/realtime-messages). A position every 5 seconds is 720 an hour for a phone; three phones watched 2 hours a day for 26 days is about 112,000, about 6% of it |
| The push | None | Firebase push is already in Arka, at no charge |
| The map | None, with a caveat | A map drawn in the app from OpenStreetMap, on Android and Windows. Its public map server is for light use: heavy use needs permission and the app must name itself (https://operations.osmfoundation.org/policies/tiles/). Three people looking now and then is light use, but it is not a promise; Open in Maps stays as the fallback, and a paid map is not needed |
| The phone | The data plan the office phones have | A position is a few hundred bytes. The battery: live costs more, and only while he looks |

**Until it is built: live today, at no cost.** Google Maps on each office phone, Location sharing, with his own
Google account, set to "Until you turn this off" (https://support.google.com/maps/answer/7326816). He then sees
every office phone live in his own Google Maps, also when Arka is closed. Its limits: the person can turn it off
in Maps, and it is outside Arka (no stops, no leads, no trail for Anjali). A stopgap, and his choice.

**To decide, each with its default**

| # | Decision | Default |
| --- | --- | --- |
| 1 | When tracking runs | **Decided (R89): at any hour, on office phones.** The written rule says so |
| 2 | The trail's step, where it is 15 minutes today | **Decided (R89): every 10 minutes**, a number in his Settings |
| 3 | A tracked phone that is not ready at check-in | Check-in works; he gets a notice and People shows what is missing. The other way: no check-in until it is fixed |
| 4 | A notice to him when a checked-in phone is silent for 20 minutes | Yes, in office hours, one a phone a day |
| 5 | Google Maps sharing until the build | His choice |
| 6 | The make and model of each office phone | Needed for the setup card: the settings have other names on each make |
| 7 | After check-out, who sees the office phones | Only the CEO. The trail of those who see attendance stays within check-in and check-out |

**The screens (drawn 1 Dec 2026, request R89, note 150; shown, waiting for his word)**

In `design/new-look/live/` (PNG and canvas files), drawn by `design/new-look/leads/gen/b_live.py`; `LiveSheet.png`
shows the five phone screens side by side.

| Board | What it is |
| --- | --- |
| `LiveMap` | Last seen on the phone, with List and Map. The CEO's map with Live on: a Live tag, a pin for each office phone, the people as rows in a sheet under the map |
| `LivePerson` | One person, live: the map with the day's trail (dotted between the 10-minute positions), the stops numbered, the live tail as a solid line; where he is, how old the position is; speed, accuracy and battery as three figures; Call and Open in Maps; the day's stops |
| `LiveSilent` | A silent phone: since when, the last position, the reason when the phone told it, the battery then; Call and Open in Maps |
| `TrailDay` | What the manager and the telecaller see: Last seen with its time, the day's trail and stops on a map, the list of stops. No live |
| `LiveSettings` | His Settings, Location: the one switch Live location, the trail's step (10 min), and each office phone as Ready or Fix |
| `LivePins` | The pin: a person keeps the initials, the ring says the state (live and moving, live and not moving, last seen, silent, after check-out, fake GPS), always with its word |
| `LiveWindows` | Last seen as a map on the PC: the people and the chosen person's day on the left, the map on the right |

The map in the boards is a sketch of our own that stands in for the real one: the app draws OpenStreetMap's map,
with its credit line in the corner. One page, Last seen, holds both levels: everyone who sees attendance gets
List and Map with the trail; live is what the CEO's map adds when his switch is on.

## 3. The build, when he says so

The rules in the database, as always, and old phones keep working (no function changes its signature).

- Leave: a leave table with its requests in the attendance requests that exist; the days-off rules read it; cover
  reads it at the start of the day; the pickers show On leave.
- Live location, step 1, the base (the part that can fail on a phone, so it goes first and is tested for two
  working days on the office phones: swipe, restart, update, each make):
  - The service of its own: a foreground service package chosen at the build (for example
    `flutter_foreground_task`); the position stream, `StopDetector`, the queue and the sending move into it.
    `tool/platforms.sh` writes its entries into the manifest.
  - Its restarts (after a restart of the phone, after an update, the 15-minute check), and the notice's new words.
  - A device key made on the phone at sign-in, its hash kept in the database: the service signs its calls with
    it, not with the person's session, so the service and the screen never fight over the session. The key is
    made on the phone and is never in the code or a doc.
  - A new function for the service's positions, with the battery level; `location_sync` keeps its signature for
    old phones. A table of 10-minute points (the step is a setting), deleted after 7 days. Last seen and Silent
    (20 minutes) read from it.
  - The service runs at any hour on office phones. The points sent after check-out are readable only with
    `location.live`; the stops and the trail of those who see attendance stay within check-in and check-out.
  - The phone check, reported at check-in; the mocked flag on a position.
- Live location, step 2, live:
  - The right `location.live`, given to the owner role only. No function counts `view.all` or
    `attendance.view_all` for it.
  - The setting Live location, off, changed only with that right.
  - A function for the map's 2-minute request: it checks the right and the setting, and sends the push at once
    through the push server function (the job `arka-push` runs each minute, which is too slow here).
  - A table with one live row a person, in the live feed, readable only with `location.live`; the map reads it
    with `watchLive`.
  - A log row each time he watches (who, whom, from when to when). No screen for it.
  - The map on the phone and the PC, built from `app/lib/core/ui`, after its board is drawn and approved.
  - New error codes with plain words in the repository's `explain()`.

## 4. After his test: the day on the map, and how fast live moves (proposed 3 Dec, request R93)

He tested Build 20 and said (notes 156 and 157): the trail on the map is not robust; capture the trip of a visit,
store a ping every 5 to 10 minutes as usual, and show a ping on the map only for the time he asks about, not every
ping; otherwise live is fine, but the live pin moves only about once a minute. **Proposed, not approved. No code.**
The board is `design/new-look/live/DayMap.png`.

**What was found.** The day screen draws every 10-minute position as a ring and joins them with a dotted line. A
real position is off by 10 to 50 m, some by far more, so a working day of 50 to 60 rings is a tangle around every
place the person stood, and the dotted line says nothing true about the road taken.

**The rule: store every position, draw only what answers a question.** The positions are stored as today (one
every 10 minutes while checked in, at any hour on office phones for the CEO; the step is a setting of 5 to 60).
The day's map draws three things and nothing else:

| On the map | What it is | Why it is exact enough |
| --- | --- | --- |
| The stops | The places the phone stayed (5 minutes or more within about 100 m), numbered, with their list under the map, as today | A stop is many positions agreeing with each other |
| The visit's trip | From Start the trip to I have reached, Arka keeps a position a minute and draws them as one line, named by the customer, with its minutes and its km | The phone is moving on a task Arka knows, with a start and an end that a person tapped |
| Where at a time | A time bar under the map, the working day from end to end with the stops marked on it. He drags it, or taps a time: one pin shows where the phone was then, with the time of the position it comes from and how exact it is | One position is shown as one position, never as a road |

- Between two stored positions the bar says so: "between 11:40 and 11:50 am", with both ends shown faintly.
- Nothing is joined outside a visit's trip. No dotted line.
- A weak position (worse than 100 m, or a jump no vehicle makes) is kept, but is not drawn and does not count in a
  stop.
- One line sums up the day: first and last seen, the stops, the visits, the km on trips.
- Who sees it stays as built: those who see attendance, from check-in to check-out; the CEO at any hour.
- Kept 7 days, as today.

**Live, as he saw it (note 157).** Built in Build 20: while his map is open a moving phone sends every 5 seconds
and a standing one every 30, with a safety send once a minute. A pin that moves once a minute means only the safety
send arrives. Two likely causes, to be measured on each make of office phone: the phone's position stream goes
quiet when Arka is in the background, or the phone reports no speed, so Arka takes a moving phone as standing.

For the next build:

- In live the service asks for the position itself every 5 seconds, and does not wait for the stream.
- It sends on any move of 10 m or more, whatever the speed reading says; standing still, every 30 seconds.
- The pin shows its age in seconds ("8 s ago"), so a slow phone is seen at once.
- The safety send stays.

**The build, when he says so.** The trip's positions go into the table of positions that exists, marked as a trip's
with the visit they belong to, and are deleted with the rest after 7 days; the service keeps one a minute while a
trip is open. A function gives a day as its stops, its trips and its stored positions; the time bar reads the
positions on the phone, so dragging it asks nothing of the network. The day screen on the phone and the PC to its
board, with screenshot tests. Old phones keep working: nothing changes its signature.

**The decisions, with their defaults**

| # | Decision | Default |
| --- | --- | --- |
| 1 | The day's map | Stops, visit trips and one pin for the time picked. No ring for every position, no dotted line |
| 2 | A visit's trip | A position a minute from Start the trip to I have reached, drawn as one line with its minutes and km |
| 3 | How long positions are kept | 7 days, as today (30 is possible at no cost: about 60 rows a phone a day) |
| 4 | Live | A moving pin every 5 seconds while his map is open, as designed. To confirm: that once a minute is too slow, not what he wants |
