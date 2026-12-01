# Build 20: everything on the list, from notes 101 to 151

Asked on 1 Dec 2026, 11:47 pm (request R90): "like bro have code like agra or up or something like some one letter
or something then yeah otherwise yes to everything from my side build the app now with all the things in the list".
It lifts the rule of request R74 (only design, just note) and approves every default still open. Built on the branch
`check/b20`, piece by piece, one release at the end.

The specs: notes 101 to 151 of `docs/testing-notes.md`; `docs/leads-visits-quotes.md`, section 25 (after the visit,
approved 1 Dec, request R87); `docs/attendance-leave-and-live.md` (leave, approved at R89; live location, his decisions
of R88 and R89); the quote design of `design/new-look/quote/` (pages 1 and 2, finalised 1 Dec, request R85).

**His answers in R90, taken as decided:** the lead code is two letters for Agra and a running number, AG1001 on; the
letters are a setting and the number alone finds the lead. Every default still open stands: on live location the CEO
alone sees the phones after check-out, a phone that is not ready can still check in (he gets a notice), and a silent
phone is a notice after 20 minutes in office hours; on leave Anjali's backup is the CEO, half days are allowed, the
reasons are Sick, Personal, Family and Out of town, up to 15 days in one request; the seven map boards are approved.

| Piece | What | State |
| --- | --- | --- |
| P | The office pin at Shastripuram, 27.198554, 77.933763, with 100 m around it (note 101) | Done (d8946e1) |
| W1 | WhatsApp sends the quote PDF with the message (note 102) | Done (a4c74c8) |
| S | My Day puts the day's work first; the spot checks are one row after it, with their list behind (note 103) | Done (e664be2) |
| H | The hand pointer on every tap on Windows: `ArkaTap` in the design system, and a test that keeps it (note 104) | Done (ff57c83) |
| O | Remove an option never sent, or withdraw a sent one with a reason (`quote_option_remove`, note 106) | Done (a09e350) |
| C | The lead code: AG and a running number (`leads.code`, setting `crm.lead_code_letters`), searched by its number alone (note 151) | Done (6d89968) |
| V | After the visit (section 25): the feedback call (`visit_feedback`, Went well, Has a concern, Did not happen, No answer), the brief and the two views on the lead, Talked today before a call, Ask for a cover call (in place of Hand back), cover calls by themselves for follow-ups 2 working days late, Give up the lead, the concern and the disputed visit on Needs attention, the scorecard (covers, given up, not done), spot checks for typed talks only, Settings, Sales (After the visit, the lead code). The feedback call is never the lead's next action | Done (8efac75, b636d1a) |
| L | Leave: Ask for leave and Put on leave, the approval, On leave in attendance and the pickers, the cover from the morning, the visits of those days listed at approval, Anjali's leave to the CEO | Done (5380d9d, 9a18e6f, ef2db16) |
| Q | The quote PDF and form in the simple design: pages 1 (versions A and C, home and commercial) and 2; the contact on the quote; ACDB & DCDB of one make with a default and a list in Settings; cable lengths; earthing GI or copper bonded at 1, 2 or 3 m; residential or commercial; the front page version in Settings and the form; the page order and which pages show; the new logo; hot dip 15 years | Done (1174dac, b258abb, ded5bfd) |
| R | The responsive pass: no tab or label cut on narrow screens (note 105): every phone picture is drawn again 360 wide with the font at 115%, and Flutter fails on any overflow | Done (c825edd, ddb5257) |
| G | Live location, Step 1 (the base: a location service of its own with its restarts, a key made on the phone, one position every 10 minutes, the phone check, the mocked flag and the battery) and Step 2 (live for the CEO only: the right `location.live`, the Live location switch, the map from the design system, the 7 boards of `design/new-look/live/`) | Done (7551f90, 420ac12, 20ebcbe, 165d36b, 34f4adf, 83ef60b) |
| X | Merge, release, the Build 20 test list, reload the demo data on the test database | Done (7a88a33, 628ab77, 04fbfe6): merged into `main` 2 Dec at 3:36 am IST; the office phone's first setup step named a build number the app does not show, so it was set right and merged again at 3:44 am; released at 3:58 am as "Build 24" in the app (the App workflow's run 24, Android and Windows, signed with the ST Green key; run 23 gave way to it). The Database workflow (run 21) applied the eight Build 20 migrations to `arka-test` and deployed the server functions, `push` with the wakes. The demo data loaded again (run 4: 30 leads, 10 jobs, 28 open lead tasks, 2 service tickets, with a feedback call, a concern and two leaves). The test list is "Build 20: what to test" in `docs/testing-notes.md` (32 checks) |

**Not in this build:** page 3 of the quote (waits for his points and photos); whether the app's green moves to the
quote's forest green (note 123, his choice); Google Maps location sharing (not app work); the pair model and rows 1 to 3
of section 22; Arka 2. Off-grid (note 117), decided once the quote code was read: it stays greyed with "Being built" in
the quote form, as since 26 Nov, because an off-grid system needs parts (batteries sized for backup, a charge
controller or an off-grid inverter) and steps (no net meter, no subsidy) that the quote maker does not have yet.

**How Q was built (2 Dec):** Short is now the simple quote of 1 Dec (`design/new-look/quote/simple`): page 1 (the S7
logo, the customer, the kW with On-grid or Hybrid and Residential or Commercial, the 3D home on a home quote, What we
install as one table, then version A, the warranty and the price side by side, or version C, the price as the table's
last line and the warranty as one line), page 2 (You book, we do the rest; the six steps; how you pay us as three tiles;
Ready to book with the contact; the terms). Full keeps its five pages. The quote form adds Residential or Commercial
(a commercial site takes no subsidy; a new quote starts commercial when the bill's connection says so), Contact on the
quote (the office number or anyone who works leads, with his phone from People; by default the lead's executive; a
person with no phone in People puts the office number on the quote) and The PDF (Short or Full, the front page, the
pages with their order and a switch each); the ACDB & DCDB picker takes one make (the default make first), the cables
take their metres (AC, then DC), the earthing takes 1, 2 or 3 m. Settings, Quote Maker, PDF holds the default front page
and the pages of each kind. In the database (`20261202140000_build20_quote.sql`): the settings `front` and `pages`,
JSW the make and the default of the ZAM and hot-dip structures, hot-dip 15 years, earthing rods of 1 m. The won sheet's
segment follows the quote's.

**How G was built (2 Dec):** each tracked office phone runs a location service of its own (flutter_foreground_task
9.2.2, the last for Flutter 3.29), at any hour, with Android's notice "Arka is sharing this office phone's location" the
whole time: a swipe does not stop it, it starts again after a restart of the phone, after an update and when Android
closed it, and a data push wakes it. The phone makes its key once (64 hex characters, kept on the phone); signing in
gives it to the person (`device_key_register`; the database keeps only its SHA-256, never readable from the app). Each
minute the service may take the 10-minute point (the step is in Settings) with its accuracy, speed, heading, battery
and Android's mocked flag, keeps the stops while checked in, and calls `location_push` signed with the key, not a
session; with no network everything waits on the phone. Points outside the check-in are after hours: only
`location.live` reads them; Last seen and Silent read the points inside it. While the CEO's map watches (two minutes,
renewed each minute while it is in front), the phone sends the position now every 5 s moving and every 30 s still; it is
not kept, only the newest. The server function `push` sends the wakes: from his map at once, and for any tracked phone
quiet for 15 minutes (the design's 15-minute check, done from the server, so no other plugin is needed). A phone not
ready while checked in gives the CEO one notice a day; a silent phone gives one notice a phone a day, in office hours.
Last seen has List and Map (LiveMap, LiveWindows); a person's day opens with the map: live (LivePerson), silent
(LiveSilent) or the trail (TrailDay); Settings, Location has the switch, the trail's step and each office phone as Ready
or Fix with its setup steps (LiveSettings); the pins follow LivePins. The map is OpenStreetMap's (flutter_map 8.3, with
its credit); the screenshots draw a sketch. In the database (`20261202150000_build20_live.sql`): the right, the two
settings, `device_keys`, the point columns and their read rule, `live_positions` (in the live feed), `live_watches`,
`live_wakes`, the functions, and the wakes in `push_due` and `push_done`. The Android build declares the service and
raises Kotlin to 2.1.0 (the plugin needs 1.9.10 or later). To test on the office phones for two working days before it
is relied on: a swipe, a restart, an update, each make (`docs/attendance-leave-and-live.md`, section 3).

**Checks at the release:** database tests 1245 pass, here and on the Database workflow before it applied the migrations to `arka-test`; `rpc_check.py` 173 calls, 0 problems; the app's Check (analyzer, unit tests, 221 screenshots, each phone picture drawn again 360 wide at 115%) passes on the merged code; the Android and Windows apps build. Not tested here: the office phones themselves. Live location is relied on only after two working days on them (each make, a swipe, a restart, an update; check 27 of the test list).
