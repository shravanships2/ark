# Build 15: where it stands, and the rest split in three parts

Written 13 Nov 2026, 11:45 pm; updated 14 Nov 2026, 11:25 am (Part 2 done). Read this first in the next session.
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

Nothing of Build 15 is on `main`. The phones still run Build 14 and the live database is unchanged.

## 2. Every piece: done and left

| Piece | Branch (head) | State on 13 Nov, 11:45 pm | Left |
| --- | --- | --- | --- |
| Base | `build15` | Done. CI green, Android and Windows builds included | Nothing |
| db-platform (roles, View everything, customers, places, location trail) | merged into `build15` | Done and merged. 693 database tests pass (78 new) | Its part of SCHEMA.md. The Drive test function and the Drive steps (`docs/ACCOUNTS.md`, section 7) are written (13 Nov) |
| db-leads (notes 23 to 28, 30 to 32, 36, Today feed, lead intake) | merged into `build15` | Runs and is merged (13 Nov, 11:40 pm). 753 database tests pass (60 new, one group for every item of section 4.3). The edge functions `lead-intake` and `retention` are written, type-checked and tried locally. Its SCHEMA.md part and demo data were written in Part 2 | Nothing |
| db-jobs (Torrent, DVVNL and loan steps, waits, issues, give, trips, team) | merged into `build15` (f4766c4) | Done and merged (14 Nov). All 16 sections (about 2,450 lines). 829 database tests pass on `build15` (73 new for the job process; the old ones updated for the new steps). Running jobs re-laid on a copy of the Build 14 demo: no done step lost | Nothing |
| app-leads | `check/app-leads` (107a50e) | 33 files. Analyzer, tests and screenshots pass | Go through section 5.1 once and confirm every item; check the calls against the final database |
| app-platform (roles, Settings, attendance approvals, Customers, polish) | `check/app-platform` (b274781) | 42 files. Analyzer, tests and screenshots pass | Go through sections 5.3 and 5.6 once and confirm every item |
| app-jobs (new steps, checklist, waits, issues, Give to, Team, running job, Outside work, trips) | `check/app-jobs` (dc4f1a1) | Done (14 Nov). Analyzer, tests and 11 new screenshot tests pass (CI run 43563354404); every database call matches the final database (`tool/rpc_check.py`: 96 calls, 0 problems); every item of section 5.2 found in the code | Nothing until the merge (Part 3 step 2) |
| app-day (My Day, Home, tabs by rights, location trail, one-tap updates, offline) | `check/app-day` (7628f66) | 26 files. Does not compile yet (analyzer and screenshots fail). No tests | Fix the analyzer errors, add tests and screenshot tests, confirm against section 5.4 |
| Merge, fix-ups, release | | Not started | All of it (Part 3) |

Known first failures, to start from:

- db-leads: fixed on 13 Nov (the old `lead_next_proposal` is dropped before the new one is made).
- db-jobs: fixed on 14 Nov (the handover now waits for the last 15%, so the old test pays and verifies
  it before Solar ON closes).
- app-day: the analyzer fails (CI run 43477090071, job 132063603329).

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

1. app-day: fix the analyzer errors; tests and screenshot tests; confirm against section 5.4 (the new
   task kinds, the Today feed, Needs attention in two sides, tabs by rights, the location trail,
   one-tap updates, offline).
2. Merge the four app parts into `build15`; `python3 tool/rpc_check.py` with 0 problems.
3. CI with `[native]` in the commit message (the Android and Windows builds).
4. One merge to `main`; watch `db.yml` (migrations, edge functions) and `app.yml` (Build 15 in the
   "test-latest" release).
5. Update the testing notes (statuses and the Build 15 test list); send Bharat the test list and the
   setup steps (the Android signing key, the Drive connection).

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
- DVVNL: where "Estimate paid" comes, the switch-on, the meter and the last 15% (defaults in
  `docs/build-15.md` section 1).
- The JCR: on Torrent jobs it is made after the switch-on and submitted at the Torrent office; on DVVNL
  jobs it goes inside the DVVNL file, so there is no separate submission step.
- The days given to the new steps (each one can be changed in Settings, Jobs, Steps of each stage): JanSamarth
  application 1, bank file 2, bank file submitted 2, DVVNL file signed by the JE 3, signed file
  submitted 2, WCR file at the bank 3, JCR made 1; subsidy redeemed checked after 7 days on Torrent and
  15 on DVVNL. An issue is due in 3 days unless a date is picked.
- Loan jobs: what the handover waits for; the rest of the bank process.
- Confirm that the Operations manager verifies, reverses and refunds money.
- Anjali's status card is built as proposed unless he says otherwise.
