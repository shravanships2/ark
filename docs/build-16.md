# Build 16: Step 1, the leads (the build contract)

Started 25 Nov 2026 (request R38). The spec is `docs/leads-visits-quotes.md` (sections 1 to 17) and the Part A
boards (`design/new-look/README.md`, section "Step 1, Part A"; canvas page "Step 1: new screens"). Quotes
wait for Step 2: the quote at the site, the price list, the quote request and the Quote desk are not in this
build; the Build 15 quote task stays as it is.

## How it is built

- Branch `build16` from `main`; each piece on a `check/b16-<piece>` branch, checked with `bash tool/ci_check.sh`,
  then merged into `build16`. Only the final merge goes to `main` (it makes the release).
- Database first in each part: a new migration (never edit an applied one), its functions with rights checks
  and the server's clock, tests in `supabase/tests/run.mjs`, `SCHEMA.md`, `python3 tool/rpc_check.py`.
- Old phones keep working: new columns and parameters at the end with defaults; `dots`, `stage` and the old
  functions stay filled and callable.
- Jobs are on hold. The only Jobs change is the label below. Shared pieces must not change how Jobs screens
  look: the 3D pictures are turned off under the Jobs routes (`ArkaLineIcons`).
- After each piece: this file's table, `docs/HANDOVER.md` (Now) and `docs/PLAN.md` (request log), pushed.
- The Check workflow's screenshots job reports success even when tests fail (its `tee`): read the last line of
  `ci/shots/shots.log` ("167 tests passed") and check its commit (`git log -1 FETCH_HEAD` on `shots/<branch>`).
  `tool/ci_check.sh` now brings the screenshots back every run (a pipe cut by `head` used to stop it first).
- The database tests run on a fixed clock: `run.mjs` sets the date to Wednesday 18 Nov 2026, 11:00 am IST, moving on
  in real time, so the tests that depend on the hour pass at any time of day. `ARKA_TEST_REAL_CLOCK=1` uses the real
  clock. 920 pass (25 Nov, commit 6da6a7f).

## The parts

| Part | Piece | What | State |
| --- | --- | --- | --- |
| B | B1 | The 3D pictures as app assets (`app/assets/art3d/`, the 51 PNG at 288 px), `ArkaPicture`, and the design system's icon places (tiles, quick actions, buttons that are not filled, the tab bar, the sidebar, notes, search, round buttons) drawing the picture for an icon that has one (`arkaPictureFor`). Arrows, ticks, the three dots, tags and the glyph on a filled button stay lines. WhatsApp buttons draw `app/assets/brand/whatsapp.png`. Jobs: line icons kept (`ArkaLineIcons` around the Jobs routes) and the label "Preview. Jobs show sample data and are not fully built yet" over every Jobs page (the shell, `JobsPreview`) | Done 25 Nov on `build16` (167 screenshots pass) |
| B | B2 | Done 25 Nov, merged into `build16` (751a6a1): the new look's colours (ground, ink, quiet text, one green, statuses), cards, groups and Windows cards with a hairline and corners 16, no shadow; Jobs take the 3D pictures (R39), the label stays. `UI.md` has the tokens. 407 unit tests, 180 screenshots |
| B | B3 | The app icon: Android adaptive icon (foreground `design/new-look/art3d/app-icon-foreground.svg` on white) and the notification mark, the Windows `.ico`, set by `tool/platforms.sh` | Done 25 Nov on `build16`: `tool/app_icons.py` makes the launcher, adaptive and notification icons and the `.ico` into `app/platform/`, which `tool/platforms.sh` copies in; notifications show the mark. Android and Windows builds pass |
| C | C1 | Done 26 Nov on `check/b16-finish` (request R41). 25 Nov: the Leads screens and My Day follow their boards through the Build 16 pieces and the new look is everywhere (B2). 26 Nov, the board-by-board pass with `tool/compare.py`: Home on the phone to HomeMorning (the greeting with the sun, the day's counts by kind with late in red, the next visit with its picture, Leave by, the four steps and the next step's button, Today as My Day rows with See all; the check-in line and the won ladder kept, the avatar and the old number tiles gone); the Leads list on the phone to LeadsQueue and LeadsRated (Leads with "31 open, 5 due now", the add button, the views in one row that scrolls with the chosen one in dark ink, the Up next card with Call and WhatsApp, rows in two lines with the action in bold and how they pay on the right); More on the phone to its board (the person in one row with the profile behind it at `/more/profile`, one-line rows in Work, Team and Settings, Log out on its own) |
| D | D1 | The rating. Database: `leads.rating` (`hot`, `warm`, `cold`, `not_fit`, null for New) and `leads.rating_why` (jsonb: reasons and risks), worked out in `private.lead_refresh` by the rules of section 2 with the numbers in `settings.crm.rating`; nightly refresh; `lead_list` and the lead page read them. App: the word with its picture on every Leads screen, the Hot view, "Why Hot" | Done 25 Nov on `build16`. Database: migration `20261125100000_build16_rating.sql` (14 tests) and `20261125110000_build16_hot_attention.sql`: Needs attention gets `hot_quiet`, a Hot lead nobody reached out to for a working day (9 tests; the limit `crm.rating.hot_quiet_minutes`). App: the word and picture beside the name in the queue rows, the Windows table, the Pipeline cards, the lead page, Ask to help and the technical check; Why Hot on the lead page (reasons, the last talk, risks, still to ask); the Hot queue (after New, first for an executive); inside one day Hot, Warm, Cold (visits and the rest of today keep to the clock); Sales settings, Lead rating. Checks green: analyzer clean, 377 unit tests, 167 screenshots. The follow-up days after a quote by rating wait for Step 2, with the quotes |
| D | D2 | The first call form (section 12). Database: new lead columns `size_wanted_kw`, `system_type`, `structure`, `registry`, `bill_same_name`, `itr`, `precheck` and `first_call_at`; `lead_first_call(p_lead, p_answers, p_end jsonb)` saves as she types and closes the call with its ending. App: the form on the phone and the tablet layout | Done 25 Nov on `build16`. Database: migration `20261125120000_build16_first_call.sql` (17 tests): the answers on the lead (also `applicant_over_age` for the age limit and `decides_when` for the tap), the pre-check and the decision day worked out by a trigger on every change, `crm.loan_precheck.max_age` 55; `p_end.kind` lets a WhatsApp call end the same way. App: the form inside the call sheet at the first Connected call (two columns on a wide screen), saved as she types, Save checks the musts. The call from the tablet to her phone comes with G1 (push). Checks green: 384 unit tests, 169 screenshots |
| D | D3 | Closing with a reason (section 13). Database: `settings.crm.close_reasons` (groups, reasons, closes as, facts asked); `lead_close(p_lead, p_reason, p_facts, p_note)` files the lead as Lost, Nurture or Disqualified; `lead_mark_lost` and `lead_mark_later` stay for old phones. App: the close sheet | Done 25 Nov on `build16`. Database: migration `20261125130000_build16_close_reasons.sql` (16 tests): twenty reasons in ten groups, `leads.close_reason_key` and `close_facts`, `lead_close`, `close_installers`; a typed reason from an old phone is counted when it matches a label; the settings check knows `bool`, `enum` and `strings`. App: Close the lead from Lost and Nurture. The call sheet's own closes still send words (counted when they match). Checks green: 387 unit tests, 171 screenshots. Also fixed: a link to the test packages had been committed with D2; it is out and `node_modules` is ignored as a file too |
| E | E1 | Progress (section 3). Database: `lead_progress(p_lead)` from what exists (timeline, survey_bookings, site_checks, quotes); `lead_list` gets `visit_state` and `quote_before_visit`; the stage words Visit booked and Visit done. App: the Progress card, the 4-part ring, "visit not done" | Done 25 Nov on `build16`. Database: migration `20261125140000_build16_progress.sql` (8 tests): `lead_progress`, `lead_visit_facts` (the list is security invoker, so the two facts come through a public function that answers only for leads the person may open), the stage words. App: Progress in the stage card (read from the lead page's facts, as `lead_progress` does), the ring in the header and the queue rows, "quote sent, visit not done", the executive's visit worded as a site visit everywhere. Checks green: 171 screenshots |
| F | F1 | The visit steps (sections 4 to 6). Database: new `survey_bookings` columns (confirm call result, left at and where, reached at and where, the code's state, meeting start and end, the proof, the wait, moves by the customer and by us, why it was missed) and functions `visit_confirm`, `visit_leave`, `visit_reach`, `visit_code_check`, `visit_start_without_code`, `visit_wait`, `visit_end`, `visit_late`, `visit_hand_over`; the code itself through a server function behind the switch `settings.crm.visit_code` (off until the WhatsApp number). App: the lead page's first card through the steps, the visit bar, one row per visit in My Day, the exceptions | Done 25 Nov, merged into `build16` (b1367c7). Database: migrations `20261125150000_build16_visit_steps.sql` (20 tests) and `20261125160000_build16_visit_day.sql` (10 tests): `visit_move` says who asked for a move, counted apart; two moves by the customer are a risk on the lead; the call before leaving closes itself once confirmed or on the trip; a meeting left open closes at 8:30 pm as No result given (pg_cron) and shows in Needs attention as `visit_no_result`; the code's server function waits for the WhatsApp number (`visit_code_check` answers `code_off`). App: the lead page's first card through the steps and the exceptions (`lead_visit_steps.dart`); the visit bar above the phone tab bar (`visit_bar.dart`), with Still in the meeting? after 2 hours; one row per visit in My Day with the road, Leave by and the next step (`my_day/my_day_visit_row.dart`); Another time asks who asked. Checks green: analyzer clean, 395 unit tests, 176 screenshots |
| F | F2 | Done 25 Nov with the quote desk (Step 2 C), merged into `build16` (40c868a). Database: migration `20261125170000_build16_meeting_and_quote_desk.sql` (23 tests): `meeting_end` (the musts, how ready, the quote now, mine or the office's, close), the right `quotes.desk` (the CEO's role), `quote_requests` with `quote_request_add`, `_assign`, `_start`, `_cancel`, Ready and Sent from the quote itself, a quote after a visit without photos marked an estimate, `quote_request_late` in Needs attention. App: End the meeting (`lead_meeting_end.dart`) from the visit card, the visit bar and a meeting Arka closed; Ask once on the sheet after a call; a visit as one folded line in Activity; the quote desk on the phone (More) and the Windows Quotes page. Checks green: analyzer clean, 397 unit tests, 179 screenshots |
| F | F3 | Done 25 Nov, merged into `build16` (426e2d7). Database: migration `20261125180000_build16_location.sql` (14 tests): the pin's source and who set it, `lead_set_location` (outside India refused, a confirmed pin replaced only with a yes), confirmed at the site within the radius, `visit_move_pin` (a move over 1 km kept for the CEO), `crm.location.far_km` and the message `location_ask`; server function `maps-link` for short links. App: the Location line in Details (Paste location, Ask on WhatsApp, Open in Maps, Change), the check before saving, the ask at booking, Share to Arka on Android (`receive_sharing_intent`, the manifest's SEND filter from `tool/platforms.sh`), the route on Start the trip and on the visit bar. Checks green with both apps built: analyzer clean, 404 unit tests, 180 screenshots |
| G | G1 | Done 25 Nov, merged into `build16` (7f887e6). Database: migration `20261125190000_build16_push.sql` (11 tests): `push_devices`, `push_register`, `dial_on_phone`, `notifications.pushed_at`, time to leave made by the job each minute, quote requests ring their maker, the job `arka-push` calling the server function `push` (FCM v1 with the service account in its secrets, passed by the Database workflow). App: `calls/push_service.dart` (Firebase with the settings the App workflow reads from google-services.json), taps open their screen, a dial push dials; Call on the tablet rings her phone. Both apps built; 407 unit tests, 180 screenshots |
| G | G2 | Done 25 Nov, merged into `build16` (edc9d19). The popup on opening (`updates/update_prompt.dart`): the build that is ready, the build he has, up to three lines of What is new, Update now and Later; at most 3 a day, 2 hours apart, counted on the device; never over a visit or a form. The release notes carry What is new from `app/WHATS_NEW.md` (App workflow), also on the Updates page. 406 unit tests, 180 screenshots |
| H | H1 | The merge, the release, the Build 16 test list in `docs/testing-notes.md` | |

## Step 2 C and D (in this build, R39)

- C, the quote desk: done with F2 (`20261125170000_build16_meeting_and_quote_desk.sql`): quote requests, the desk (the CEO by default, `quotes.desk`), Give to, Being made, Ready and Sent, the phone's Quote desk and the Windows Quotes page.
- D, the technical survey: done 25 Nov (`20261125200000_build16_tech_survey.sql`, 8 tests): the survey's visit steps and guided form on the technician's screen, its push, and the Windows Visits page. `build16` at ab8e32a.
- B, the price list and the quote priced by Arka at the site: waits for Bharat's prices; the price is typed by hand until then.

## Finishing (request R41, 26 Nov)

Everything still open in `docs/leads-visits-quotes.md` for leads and quotes, apart from what waits for the
WhatsApp updates number and the price list, built on `check/b16-finish` and merged once into `main`:

- The follow-ups after a quote by the rating (section 2): Hot 1, 2, 4, 7; Warm 1, 3, 7, 15; Cold 3, 10, then
  Nurture. Migration `20261126100000_build16_quote_days.sql` (`private.quote_days`; `quote_went` and
  `proposal_for` read it; `crm.rating.hot_quote_days` and `cold_quote_days` in Settings, Sales). 991 database
  tests.
- The office choice of the quote task is a quote request (section 7), with a note, the budget, Urgent and who
  sends; End the meeting has Urgent, who sends, and the bill photo with the connection facts (section 6).
- Leave by on the lead page's visit card; Book the visit again on the call sheet after a missed visit; the
  no-photos line in Progress and "Estimate, roof not seen" on the quote after it (sections 4 and 15).
- The Location line in Add a lead and the first call form; Open in Maps on the My Day visit row and the
  technical survey; Share to Arka asks which lead when none was opened; Settings for the far-away distance
  (section 16).
- The pictures at the empty lists and moments (section 14): all calls done, My Day, the quote desk, the loan
  pre-check mark, the wait clock, and the Won moment to its board (`won_moment.dart`). `ArkaMoment` in
  `core/ui`.
- C1, the board pass of Home, the Leads list and More (the row above).

Checks green on `check/b16-finish` (be20745): 991 database tests, analyzer clean, 411 unit tests, 181
screenshots, the Android and Windows apps built (ca705a4). Merged into `main` at 1:32 am on 26 Nov (f7d0bc7),
with checks 18 to 32 in `docs/testing-notes.md`.

## The merge (part H)

Merged into `main` on 25 Nov at 11:57 pm (483f2a3), after 983 database tests, 407 unit tests and 181 screenshots passed, both apps built. Test list: `docs/testing-notes.md`, "Build 16: what to test".

## Not in this build

Quotes (Step 2), the technical survey (Step 2), inventory and attendance (after Step 2), Jobs (on hold).
