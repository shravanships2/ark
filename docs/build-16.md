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
- Five database tests fail in the IST evening on `main` too (Aryan's day, Calls to log, the unlogged calls count,
  two trip tests): they depend on the time of day. Run the tests in office hours, or pin their clock, before the
  final merge (the Database workflow runs them on `main`).

## The parts

| Part | Piece | What | State |
| --- | --- | --- | --- |
| B | B1 | The 3D pictures as app assets (`app/assets/art3d/`, the 51 PNG at 288 px), `ArkaPicture`, and the design system's icon places (tiles, quick actions, buttons that are not filled, the tab bar, the sidebar, notes, search, round buttons) drawing the picture for an icon that has one (`arkaPictureFor`). Arrows, ticks, the three dots, tags and the glyph on a filled button stay lines. WhatsApp buttons draw `app/assets/brand/whatsapp.png`. Jobs: line icons kept (`ArkaLineIcons` around the Jobs routes) and the label "Preview. Jobs show sample data and are not fully built yet" over every Jobs page (the shell, `JobsPreview`) | Done 25 Nov on `build16` (167 screenshots pass) |
| B | B2 | The new look's tokens and components (`app/lib/core/ui`, `UI.md`): ground `#F4F5F2`, ink `#14201A`, one green `#1F6B3A`, cards white with a hairline and corners 14 to 16 and no shadow, Inter in six sizes, the segmented control, chips, buttons 44 high on the phone | |
| B | B3 | The app icon: Android adaptive icon (foreground `design/new-look/art3d/app-icon-foreground.svg` on white) and the notification mark, the Windows `.ico`, set by `tool/platforms.sh` | Done 25 Nov on `build16`: `tool/app_icons.py` makes the launcher, adaptive and notification icons and the `.ico` into `app/platform/`, which `tool/platforms.sh` copies in; notifications show the mark. Android and Windows builds pass |
| C | C1 | Home, the Leads list, the lead page, Details, the sheet after a call, Add a lead, My Day and More to their boards (phone and Windows) | |
| D | D1 | The rating. Database: `leads.rating` (`hot`, `warm`, `cold`, `not_fit`, null for New) and `leads.rating_why` (jsonb: reasons and risks), worked out in `private.lead_refresh` by the rules of section 2 with the numbers in `settings.crm.rating`; nightly refresh; `lead_list` and the lead page read them. App: the word with its picture on every Leads screen, the Hot view, "Why Hot" | Done 25 Nov on `build16`. Database: migration `20261125100000_build16_rating.sql` (14 tests) and `20261125110000_build16_hot_attention.sql`: Needs attention gets `hot_quiet`, a Hot lead nobody reached out to for a working day (9 tests; the limit `crm.rating.hot_quiet_minutes`). App: the word and picture beside the name in the queue rows, the Windows table, the Pipeline cards, the lead page, Ask to help and the technical check; Why Hot on the lead page (reasons, the last talk, risks, still to ask); the Hot queue (after New, first for an executive); inside one day Hot, Warm, Cold (visits and the rest of today keep to the clock); Sales settings, Lead rating. Checks green: analyzer clean, 377 unit tests, 167 screenshots. The follow-up days after a quote by rating wait for Step 2, with the quotes |
| D | D2 | The first call form (section 12). Database: new lead columns `size_wanted_kw`, `system_type`, `structure`, `registry`, `bill_same_name`, `itr`, `precheck` and `first_call_at`; `lead_first_call(p_lead, p_answers, p_end jsonb)` saves as she types and closes the call with its ending. App: the form on the phone and the tablet layout | Done 25 Nov on `build16`. Database: migration `20261125120000_build16_first_call.sql` (17 tests): the answers on the lead (also `applicant_over_age` for the age limit and `decides_when` for the tap), the pre-check and the decision day worked out by a trigger on every change, `crm.loan_precheck.max_age` 55; `p_end.kind` lets a WhatsApp call end the same way. App: the form inside the call sheet at the first Connected call (two columns on a wide screen), saved as she types, Save checks the musts. The call from the tablet to her phone comes with G1 (push). Checks green: 384 unit tests, 169 screenshots |
| D | D3 | Closing with a reason (section 13). Database: `settings.crm.close_reasons` (groups, reasons, closes as, facts asked); `lead_close(p_lead, p_reason, p_facts, p_note)` files the lead as Lost, Nurture or Disqualified; `lead_mark_lost` and `lead_mark_later` stay for old phones. App: the close sheet | Done 25 Nov on `build16`. Database: migration `20261125130000_build16_close_reasons.sql` (16 tests): twenty reasons in ten groups, `leads.close_reason_key` and `close_facts`, `lead_close`, `close_installers`; a typed reason from an old phone is counted when it matches a label; the settings check knows `bool`, `enum` and `strings`. App: Close the lead from Lost and Nurture. The call sheet's own closes still send words (counted when they match). Checks green: 387 unit tests, 171 screenshots. Also fixed: a link to the test packages had been committed with D2; it is out and `node_modules` is ignored as a file too |
| E | E1 | Progress (section 3). Database: `lead_progress(p_lead)` from what exists (timeline, survey_bookings, site_checks, quotes); `lead_list` gets `visit_state` and `quote_before_visit`; the stage words Visit booked and Visit done. App: the Progress card, the 4-part ring, "visit not done" | Done 25 Nov on `build16`. Database: migration `20261125140000_build16_progress.sql` (8 tests): `lead_progress`, `lead_visit_facts` (the list is security invoker, so the two facts come through a public function that answers only for leads the person may open), the stage words. App: Progress in the stage card (read from the lead page's facts, as `lead_progress` does), the ring in the header and the queue rows, "quote sent, visit not done", the executive's visit worded as a site visit everywhere. Checks green: 171 screenshots |
| F | F1 | The visit steps (sections 4 to 6). Database: new `survey_bookings` columns (confirm call result, left at and where, reached at and where, the code's state, meeting start and end, the proof, the wait, moves by the customer and by us, why it was missed) and functions `visit_confirm`, `visit_leave`, `visit_reach`, `visit_code_check`, `visit_start_without_code`, `visit_wait`, `visit_end`, `visit_late`, `visit_hand_over`; the code itself through a server function behind the switch `settings.crm.visit_code` (off until the WhatsApp number). App: the lead page's first card through the steps, the visit bar, one row per visit in My Day, the exceptions | |
| F | F2 | The meeting's two musts (section 15) and its results; Ask once on the sheet after a call (section 11 C); a visit as one folded line in Activity | |
| F | F3 | The site's location (section 16). Database: lead columns `pin_source`, `pin_text`, `pin_set_by`, `pin_set_at`, `pin_confirmed_at`; `lead_set_location(p_lead, p_lat, p_lng, p_source, p_text, p_replace)`; a server function that opens a short Maps link and returns the pin. App: the Location line, Paste location (links, plus codes, coordinates), Share to Arka on Android, the check card, Open in Maps with the route, the pin made sure at the visit | |
| G | G1 | Push notifications through Firebase (note 33): a new lead, a missed call, time to leave for a visit; the call from the tablet rings her phone | |
| G | G2 | The update popup (section 17): on opening, at most 3 a day, 2 hours apart, never over a visit or a form; "What is new" from the release notes | |
| H | H1 | The merge, the release, the Build 16 test list in `docs/testing-notes.md` | |

## Not in this build

Quotes (Step 2), the technical survey (Step 2), inventory and attendance (after Step 2), Jobs (on hold).
