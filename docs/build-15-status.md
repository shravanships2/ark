# Build 15: where it stands, and the rest split in three parts

History since 23 Nov 2026: Build 15 is released. For the current state and the next step read
`docs/HANDOVER.md` and `docs/PLAN.md`, not this file.

Written 13 Nov 2026, 11:45 pm; updated 14 Nov 2026, 11:25 am (Part 2 done) and 1:30 pm (Part 3 done:
Build 15 released to the test build).
The contract is `docs/build-15.md`. The requirements are `docs/testing-notes.md`.

## 1. In short

Build 15 is one release with everything from the notes (23 to 49, the Torrent, DVVNL and bank loan
steps, outside work, issues, the roles), the rest of sprint 3a (customers, location trail, offline, the
Drive test) and the lead intake of sprint 3b.

It was started on 13 Nov as a base plus seven pieces built side by side. All seven were cut off by the
usage limit before they finished. Nothing is lost: every piece is now committed and on GitHub.

Rough measure (an estimate from what is written and what passes the checks, not a feature by feature
check): Parts 1 and 2 are done, so the whole Build 15 database and three of the four app pieces are
checked and safe to build on. Part 3 is left: app-day (My Day, Home, the field phones), the merge of the
app pieces, and the release.

Build 15 is released (14 Nov, 1:17 pm): `main` at ca69a39; the test database has the four Build 15
migrations and the edge functions `drive`, `lead-intake` and `retention`; "Latest test build" says
"Build 15, from commit ca69a39" with the Android and Windows files. The phones install it by hand once
(Build 14 has no updater); from then on Arka offers each new build itself.

## 2. Every piece: done and left

| Piece | Branch (head) | State on 13 Nov, 11:45 pm | Left |
| --- | --- | --- | --- |
| Base | `build15` | Done. CI green, Android and Windows builds included | Nothing |
| db-platform (roles, View everything, customers, places, location trail) | merged into `build15` | Done and merged. 693 database tests pass (78 new) | Its part of SCHEMA.md. The Drive test function and the Drive steps (`docs/ACCOUNTS.md`, section 7) are written (13 Nov) |
| db-leads (notes 23 to 28, 30 to 32, 36, Today feed, lead intake) | merged into `build15` | Runs and is merged (13 Nov, 11:40 pm). 753 database tests pass (60 new, one group for every item of section 4.3). The edge functions `lead-intake` and `retention` are written, type-checked and tried locally. Its SCHEMA.md part and demo data were written in Part 2 | Nothing |
| db-jobs (Torrent, DVVNL and loan steps, waits, issues, give, trips, team) | merged into `build15` (f4766c4) | Done and merged (14 Nov). All 16 sections (about 2,450 lines). 829 database tests pass on `build15` (73 new for the job process; the old ones updated for the new steps). Running jobs re-laid on a copy of the Build 14 demo: no done step lost | Nothing |
| app-leads | merged into `check/b15-app` | Done; its Quotes screenshot on Windows now shows the Quotes tab | Nothing |
| app-platform (roles, Settings, attendance approvals, Customers, polish) | merged into `check/b15-app` | Done | Nothing |
| app-jobs (new steps, checklist, waits, issues, Give to, Team, running job, Outside work, trips) | merged into `check/b15-app` | Done (14 Nov); the DVVNL places of 14 Nov added | Nothing |
| app-day (My Day, Home, tabs by rights, location trail, one-tap updates, offline) | merged into `check/b15-app` | Done (14 Nov): the 9 analyzer errors fixed; 17 unit tests (`test/app_day_test.dart`) and 10 screenshot tests; every item of section 5.4 found in the code | Nothing |
| The four app pieces together | `check/b15-app` | Merged with no conflict (14 Nov); 112 database calls, 0 problems; 363 unit tests and 168 screenshot tests pass | The Android and Windows builds, then the release (Part 3 steps 3 and 4) |

Known first failures, to start from:

- db-leads: fixed on 13 Nov (the old `lead_next_proposal` is dropped before the new one is made).
- db-jobs: fixed on 14 Nov (the handover now waits for the last 15%, so the old test pays and verifies
  it before Solar ON closes).
- app-day: fixed on 14 Nov (the update controller is typed, so it is never null).

## 3. The three parts

One release at the end of Part 3, not three releases: the pieces call each other (the lead page calls job
functions, Home calls both), so a part released alone would show errors. Each part ends at a checkpoint
that is saved on GitHub and passes its checks.

### Part 1: Leads, roles, Settings and Customers (the office side)

Database: db-platform and db-leads. App: app-leads and app-platform.

1. Done, 13 Nov: every piece committed and pushed; db-platform merged into `build15`; 693 tests pass.
2. Done, 13 Nov: db-leads runs with the old tests. Three old tests now follow the notes: the new lead
   line reads "Website enquiry, given to Anjali" (note 23), and a quote is late one working day after
   its time (note 27).
3. Done, 13 Nov: 60 new tests for db-leads, one group for every item of section 4.3.
4. Done, 13 Nov: the edge functions `lead-intake` and `retention` (and `drive`), type-checked with Deno
   and tried locally. The database workflow calls the erasure function once after each deploy.
5. Done, 13 Nov: the Drive steps are section 7 of `docs/ACCOUNTS.md` (also the project doc
   `claude/arka-drive-connection.md`), checked against Google's own pages for the 7-day rule in Testing
   and the OAuth Playground steps. The lead intake token is under "Needed later".
6. Done, 13 Nov: db-leads merged into `build15`; 753 tests pass.
7. Done as far as it can be without a phone, 13 Nov: app-leads and app-platform pass the analyzer, tests
   and screenshots; every database call matches the merged database (`tool/rpc_check.py`: app-platform
   85 calls, 0 problems; app-leads 92 calls, 3 problems, all three the job functions of Part 2:
   `lead_job_status`, `job_message`, `job_attention`); every item of sections 5.1, 5.3 and 5.6 is found
   in the code. Two screenshots looked at on 13 Nov: the call sheet
   (after Connected it asks what the customer said, with "Next follow-up" below) and the lead page on
   Windows (the new lead line "Website enquiry, given to Anjali", the late mark with the person's name)
   read as the notes ask. Left: the screenshot named `app_leads_quotes_windows` shows the Activity tab,
   not the Quotes tab, and there is no phone one: fix that screenshot test so the quote list (numbers,
   Current, Replaced, Booked) can be seen, then look at the other Leads and Settings screenshots. The
   fake data of the screenshots still calls the role Owner; the database says CEO.
8. Moved to the end of Part 2, to be written once for the whole database: SCHEMA.md and the demo data.

Checkpoint: `build15` holds the base, db-platform and db-leads with all tests passing;
`check/app-leads` and `check/app-platform` green.

### Part 2: Jobs (the job process)

Database: db-jobs. App: app-jobs.

1. Done, 14 Nov: the recipe rows for Torrent, DVVNL and loan jobs as in the notes, with the defaults of
   `docs/build-15.md` section 1. Ten new steps: JanSamarth application, bank file (12-document
   checklist), bank file submitted, Torrent survey, DVVNL file signed by the JE, signed file submitted at
   DVVNL, WCR file at the bank, JCR made, and subsidy redeemed (Torrent and DVVNL). Every step has its
   stage, order, the steps it waits for and its place (Torrent or DVVNL office, the job's bank branch,
   the PM Surya Ghar or JanSamarth portal). Running jobs are re-laid by the migration itself: on a copy
   of the Build 14 demo (10 jobs) no done step was lost, 33 steps were added, every running check has
   its wait, and no step that waits has an open task.
2. Done, 14 Nov: job team and the installation lead pick, `lead_job_status`, `job_message`,
   `job_attention`, `job_import`; the public functions, row security, the live feed and grants.
3. Done, 14 Nov: old tests updated for the new steps (the handover waits for the last 15%; Load
   enhancement starts after the portal registration); 73 new tests; the demo data for the whole build
   (a Build 15 section: Rajendra's loan file at SBI Kamla Nagar with a wait, a check and a small issue;
   Brijesh's agreement stamp on Pankaj's trip to the Torrent office; Saurav as Kamlesh's installation
   lead); SCHEMA.md for the whole database.
4. Done, 14 Nov: merged into `build15`; 829 tests pass. No fix-up migration was needed: My Day takes
   the new task kinds, and the Today feed reads the new issue lines. Found and fixed while checking:
   a wait's first check and an issue's default fix-by day fall on a working day (Settings, attendance:
   days off and holidays); a running bank wait follows the loan's bank, branch and officer when they are
   filled in later; a branch typed with its bank ("SBI Khandari") does not repeat the bank; the demo
   no longer dates any line in the future.
5. Done, 14 Nov: app-jobs calls the final functions (96 calls, 0 problems), 11 screenshot tests (the
   loan job on phone and Windows, the Payment stage, the check of a wait, the DVVNL file's checklist,
   the installation lead pick, Give to, Outside work on phone and Windows, Plan a trip, Add a running
   job), every item of section 5.2 found in the code. CI green (run 43563354404).

Checkpoint reached on 14 Nov: the whole Build 15 database on `build15` (f4766c4) with all 829 tests
passing; `check/app-jobs` green.

### Part 3: Field phones, Home, then the release

App: app-day. Then the merge and the release.

1. Done, 14 Nov: app-day compiles and is checked: the 9 analyzer errors fixed; 17 unit tests (tabs by
   rights, the trail's stops and queue, the release and the Windows script, the outbox through a restart
   and a refusal, where the new task kinds open); 10 screenshot tests (Home for the CEO and the Founder,
   Pankaj's My Day with a check, an issue, a message and a Done waiting on the phone, the phone's copy,
   Last seen, a day of stops, the update strip, its sheet and the Updates page). Found while checking: a
   My Day task named its step or issue in the link, but the job page did not open it; it does now (a
   check opens its check for the person who answers it).
2. Done, 14 Nov: the four app parts merged into `check/b15-app` with no conflict; `tool/rpc_check.py`:
   112 calls, 0 problems. The screenshot data now calls the roles CEO and Operations manager.
3. Done, 14 Nov: `build15` with `[native]` (run 43570114754): analyzer clean, 363 tests, 168
   screenshots, the Android and the Windows build all pass. The link from a check task opens its check
   sheet (screenshot `b15_check_from_my_day_phone`).
4. Done, 14 Nov, 1:17 pm: one merge to `main` (ca69a39). Database run 12: the 836 tests, then the four
   migrations applied to the test database (the running jobs re-laid on its own data) and the four edge
   functions deployed. App run 15: Build 15 in "Latest test build".
5. Testing notes updated on 14 Nov (every note Build 15 builds marked built; the DVVNL answers of 14 Nov;
   "Build 15: what to test", 28 checks with the setup steps). Left: send Bharat the list once Build 15
   is on the test build.

## 4. Progress log

- 13 Nov, 11:25 pm: Part 1 step 1 done. Part 1 step 2 started.
- 13 Nov, 11:40 pm: Part 1 steps 2 and 6 done, step 3 mostly done (finished at 11:50 pm with steps 4 and 7).
- 13 Nov, 11:52 pm: Part 1 step 5 done. Part 1 is finished except the last line of step 7 (one
  screenshot test to fix, the other screenshots to look at). Next: Part 2 step 1 (the Torrent, DVVNL and loan recipe rows in db-jobs). `build15` now holds the base, the
  roles and reach part and the leads and quotes part; 745 database tests pass. What the tests showed about
  the new behaviour: after a Connected call the app can ask what the customer said, and "thinking it
  over" gives a call in 2 days with no visit asked for; quote numbers read Q-0005, Q-0005 B,
  Q-0005 B R2 and the change line says "3 kW to 4 kW" and "price changed" (no amounts); a quote sent
  while a technical check is open is marked; a lead's documents fill the job's checklist at booking;
  the chosen quote says Booked only when Won names the quote.

- 14 Nov, 10:17 am: Part 2 started.
- 14 Nov, 11:25 am: Part 2 finished (steps 1 to 5). `build15` holds the whole Build 15 database; 829
  database tests pass. Next: Part 3 step 1 (app-day: fix the analyzer errors first).
- 14 Nov, 12:16 pm: Bharat's DVVNL answers: no estimate and no survey on DVVNL jobs; the file is signed by
  the JE of the customer's subdivision and submitted at the division office, Kamla Nagar; the last 15%
  before the handover. Built the same hour (836 database tests). Also fixed: a running job entered at a
  later stage had its installation upload locked.
- 14 Nov, afternoon: Part 3 steps 1, 2 and 5 done (see above).
- 14 Nov, 1:17 pm: Part 3 finished: the native builds pass and Build 15 is released to the test build.
  Next: Bharat tests Build 15 with "Build 15: what to test" in the testing notes. Proposed for Build 16
  (needs nothing from Bharat): the guided site survey on the phone (sprint 3b), the +1, +3 and +7 day
  escalations (3c) and the customer tracking page (3d).

## 5. How to continue

- Everything is on GitHub (shravanships2/ark). The folders `/home/claude/wt/<piece>` exist only in the
  cloud session of 13 Nov; in a new session, clone the repository and check out the branches above.
- Database checks run here in under a minute: `cd supabase/tests && npm ci`, then
  `node supabase/tests/run.mjs` from the repository root.
- App checks run on GitHub: push a `check/*` branch (a change under `app/`), then read the run. CI logs
  open without signing in: `https://api.github.com/repos/shravanships2/ark/actions/jobs/<job id>/logs`.
- Work on one piece at a time. No side by side run of seven pieces again: it used the whole limit.
- The rules of `docs/build-15.md` section 2 hold: English, no en or em dashes, View everything is read
  only, Build 14 phones keep working, never push to `main` before Part 3 step 4.

## 6. Waiting on Bharat (none of it blocks the build; defaults are taken)

- Firebase project for push notifications (note 33).
- The Android signing key: run the workflow "Make the Android signing key" once. One-tap updates need it.
- The Google Drive connection for developerstgreen@gmail.com: the steps are ready (`docs/ACCOUNTS.md`,
  section 7; project doc `claude/arka-drive-connection.md`). He can do them any time before Build 15.
- The price list (note 35) and the website (note 34).
- Torrent: days from the installation upload to the survey (default 7).
- DVVNL: settled on 14 Nov (no estimate, no survey; signed at the customer's subdivision, submitted at
  Kamla Nagar; the last 15% before the handover; the JCR is inside the DVVNL file). Bharat mentioned a small
  open point in the DVVNL process, kept as built until he describes it.
- The days given to the new steps (each one can be changed in Settings, Jobs, Steps of each stage): JanSamarth
  application 1, bank file 2, bank file submitted 2, DVVNL file signed by the JE 3, signed file
  submitted 2, WCR file at the bank 3, JCR made 1; subsidy redeemed checked after 7 days on Torrent and
  15 on DVVNL. An issue is due in 3 days unless a date is picked.
- Loan jobs: what the handover waits for; the rest of the bank process. Bharat, 14 Nov: the loan process
  is incomplete or partly wrong and he will correct it later; Build 15 keeps the defaults.
- Confirm that the Operations manager verifies, reverses and refunds money.
- Anjali's status card is built as proposed unless he says otherwise.
