# Attendance: leave, and live location on demand

A solution with no code, for Bharat's two questions of 1 Dec 2026, 10:56 pm (request R87, notes 140 and 141):
should attendance have leave, put by the person or by the CEO for anyone; and can the executives be tracked live
without extra money, or with a switch that he turns on when he wants.

- Status: **proposed, waiting for his yes.** Nothing is built.
- It belongs to the attendance part of the sprint (`docs/PLAN.md`, section 4).
- What exists today is read from `app/lib/modules/attendance/MODULE.md`, `app/lib/modules/location/MODULE.md` and
  `supabase/SCHEMA.md`.

## 1. Leave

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

**To decide, each with its default**

| # | Decision | Default |
| --- | --- | --- |
| 1 | Who can put anyone on leave at once | Those who approve attendance today |
| 2 | Half days | Yes: first half or second half |
| 3 | The reasons | Sick, Personal, Family, Out of town |
| 4 | How far ahead a request can be made, and how long a leave can be | Any day from today on; up to 15 days in one request |
| 5 | Anjali's backup when she is on leave | The CEO, until a second telecaller joins |

## 2. Live location

**Today (Build 15, note 46).** For people marked tracked, from check-in to check-out only, the phone keeps a
location service running, with the notice "Arka is sharing your location while you are checked in". Only stops
leave the phone: a stop is staying within about 100 m for 5 minutes. The CEO and those who see attendance get
one Last seen line for each person and the person's day as a list of stops, each opening the phone's maps app.
It is not a live map. The stops are kept 7 days, and a checked-in phone that sends nothing for 20 minutes is
shown as Silent.

**Three ways to go**

| Way | What he sees | What it costs |
| --- | --- | --- |
| A. As today | Where each person stopped, and when; Last seen | Nothing more |
| B. Live on demand (proposed) | He turns Live on for one person for a period and watches the position move on a map; then it goes back to stops | No money. More battery and data on that phone only while Live is on |
| C. Always live | Every tracked person on a map all day | No money. More battery and data on every phone all day, and the team is watched all the time |

B is proposed. The day's stops and Last seen answer "where was he" on most days; Live answers "where is he now"
on the day it matters; and a switch that is on for a reason is easier for a team to accept than a map that is
always on.

**How B works**

- On a tracked person who is checked in: Live, for 15 minutes, 1 hour, or until check-out. It ends by itself.
- The phone learns of it at its next sync, within about a minute (the location service is already running, so
  nothing has to wake the phone). It then sends its position every 15 seconds while moving and every minute
  while still, until the period ends.
- He sees a map with the position, the path of the period and how old the last position is ("12 s ago"), on the
  phone and on the PC, with Open in Maps.
- The notice on that person's phone changes to "Live location on until 4:30 pm". Each switch-on is kept in a log:
  who, whom, when, how long.
- The live positions are kept 7 days and then deleted, like the stops (his rule of 13 Nov).

**The limits, said plainly**

- Only between check-in and check-out, and only for people marked tracked.
- The phone must be on, with data and location on. With no network the positions wait and arrive late.
- If Arka was swiped away, the location service has stopped and Live shows "Silent since 3:10 pm", not a
  position, until Arka is opened again. To build with it: the service starting again by itself, as far as each
  phone maker allows. To be tested on the office phones before it is promised.
- A fake GPS app is not noticed today. To build with it: Android marks a mocked position, and Arka will show it.
- The start takes up to a minute.

**The money (checked on 1 Dec 2026)**

| Piece | Cost | Why it stays free |
| --- | --- | --- |
| The database | None | Supabase's Free plan gives 500 MB for a project and does not count API requests (https://supabase.com/docs/pricing). One hour of Live is about 240 small rows; all three field phones live all day for a month would be about 170,000 rows, deleted after 7 days |
| The live view | None | The page asks for the newest position every 10 seconds while it is open. If the live feed is used instead, the Free plan includes 2 million messages a month (https://supabase.com/docs/guides/platform/manage-your-usage/realtime-messages) |
| The map | None, with a caveat | A map drawn in the app from OpenStreetMap, on Android and Windows. Its public map server is for light use: heavy use needs permission and the app must name itself (https://operations.osmfoundation.org/policies/tiles/). A handful of people looking now and then is light use, but it is not a promise; Open in Maps stays as the fallback, and a paid map is not needed |
| The phone | The data plan the office phones have | A position is a few hundred bytes |

**To decide, each with its default**

| # | Decision | Default |
| --- | --- | --- |
| 1 | A, B or C | B, live on demand |
| 2 | Who can turn Live on | The CEO only (a right of its own) |
| 3 | The periods | 15 minutes, 1 hour, until check-out |
| 4 | Does the person see that Live is on | Yes, in the notice on the phone. The team is told once, in writing, that office phones are tracked in working hours |
| 5 | How long the live positions are kept | 7 days, as the stops |

## 3. The build, when he says so

The rules in the database, as always, and old phones keep working (no function changes its signature).

- Leave: a leave table with its requests in the attendance requests that exist; the days-off rules read it; cover
  reads it at the start of the day; the pickers show On leave.
- Live: a live period for a person, set by a function that checks the right; `location_sync` answers whether Live
  is on and until when, so the phone needs nothing new to learn of it; a table of live positions deleted after 7
  days; a map page; the mocked flag on a position.
