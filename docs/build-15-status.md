# Build 15: where it stands, and the rest split in three parts

Written 13 Nov 2026, 11:45 pm. Read this first in the next session.
The contract is `docs/build-15.md`. The requirements are `docs/testing-notes.md`.

## 1. In short

Build 15 is one release with everything from the notes (23 to 49, the Torrent, DVVNL and bank loan
steps, outside work, issues, the roles), the rest of sprint 3a (customers, location trail, offline, the
Drive test) and the lead intake of sprint 3b.

It was started on 13 Nov as a base plus seven pieces built side by side. All seven were cut off by the
usage limit before they finished. Nothing is lost: every piece is now committed and on GitHub.

Rough measure (an estimate from what is written and what passes the checks, not a feature by feature
check): about 60% of the code is written, about one third is checked and safe to build on.

Nothing of Build 15 is on `main`. The phones still run Build 14 and the live database is unchanged.

## 2. Every piece: done and left

| Piece | Branch (head) | State on 13 Nov, 11:45 pm | Left |
| --- | --- | --- | --- |
| Base | `build15` | Done. CI green, Android and Windows builds included | Nothing |
| db-platform (roles, View everything, customers, places, location trail) | merged into `build15` | Done and merged. 693 database tests pass (78 new) | The Drive test function (`supabase/functions/drive/`), the Drive steps in `docs/ACCOUNTS.md`, its part of SCHEMA.md |
| db-leads (notes 23 to 28, 30 to 32, 36, Today feed, lead intake) | `part/db-leads15` (13ddf42) | The migration is written to the end (21 sections, 2,372 lines) but does not run yet. No tests | Make it run (first error below), write its tests, the two edge functions (`lead-intake`, `retention`), demo data, SCHEMA.md |
| db-jobs (Torrent, DVVNL and loan steps, waits, issues, give, trips, team) | `part/db-jobs15` (511082e) | About two thirds written (sections 1 to 10, 1,635 lines): recipe columns, checklist proof, waits and checks, issues, give, outside work, trips. Does not pass the old tests yet. No tests of its own | The recipe rows for Torrent, DVVNL and loan jobs and re-laying running jobs; job team; `lead_job_status`; `job_message`; `job_attention`; `job_import`; the public functions and grants; old tests updated for the new steps; new tests; demo data; SCHEMA.md |
| app-leads | `check/app-leads` (107a50e) | 33 files. Analyzer, tests and screenshots pass | Go through section 5.1 once and confirm every item; check the calls against the final database |
| app-platform (roles, Settings, attendance approvals, Customers, polish) | `check/app-platform` (b274781) | 42 files. Analyzer, tests and screenshots pass | Go through sections 5.3 and 5.6 once and confirm every item |
| app-jobs (new steps, checklist, waits, issues, Give to, Team, running job, Outside work, trips) | `check/app-jobs` (7297ce2) | 34 files. Analyzer and tests pass | Screenshot tests for the new screens; align names with db-jobs when it is finished; confirm against section 5.2 |
| app-day (My Day, Home, tabs by rights, location trail, one-tap updates, offline) | `check/app-day` (7628f66) | 26 files. Does not compile yet (analyzer and screenshots fail). No tests | Fix the analyzer errors, add tests and screenshot tests, confirm against section 5.4 |
| Merge, fix-ups, release | | Not started | All of it (Part 3) |

Known first failures, to start from:

- db-leads: `function public.lead_next_proposal(unknown) is not unique`. The Build 14 function with one
  parameter still exists next to the new one with `p_said`. It shows in the old test after "the visit
  confirmation".
- db-jobs: `payment_not_verified` raised in the old test after "Net meter done: Solar ON, and the last
  15% falls due".
- app-day: the analyzer fails (CI run 43477090071, job 132063603329).

## 3. The three parts

One release at the end of Part 3, not three releases: the pieces call each other (the lead page calls job
functions, Home calls both), so a part released alone would show errors. Each part ends at a checkpoint
that is saved on GitHub and passes its checks.

### Part 1: Leads, roles, Settings and Customers (the office side)

Database: db-platform and db-leads. App: app-leads and app-platform.

1. Done, 13 Nov: every piece committed and pushed; db-platform merged into `build15`; 693 tests pass.
2. db-leads: make the migration run with the old tests (start with the first error above).
3. db-leads: write its tests, one group for every item of section 4.3.
4. db-leads: the edge functions `lead-intake` and `retention`; demo data; SCHEMA.md.
5. db-platform leftovers: the Drive test function, the Drive steps in `docs/ACCOUNTS.md`, SCHEMA.md.
6. Merge db-leads into `build15`; all tests pass.
7. app-leads and app-platform: confirm each against its list, fix gaps, keep CI green.

Checkpoint: `build15` holds the base, db-platform and db-leads with all tests passing;
`check/app-leads` and `check/app-platform` green.

### Part 2: Jobs (the job process)

Database: db-jobs. App: app-jobs.

1. db-jobs: the recipe rows for Torrent, DVVNL and loan jobs as in the notes, with the defaults of
   `docs/build-15.md` section 1; running jobs re-laid without losing a done step.
2. db-jobs: job team, `lead_job_status`, `job_message`, `job_attention`, `job_import`; the public
   functions and grants.
3. db-jobs: old tests updated for the new steps; new tests; demo data; SCHEMA.md.
4. Merge into `build15`; the fix-up migration `20261114130000_build15_fixups.sql` for what the three
   database parts could not see of each other; all tests pass.
5. app-jobs: align with the final function names, screenshot tests, confirm against section 5.2.

Checkpoint: the whole Build 15 database on `build15` with all tests passing; `check/app-jobs` green.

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

- 13 Nov, 11:45 pm: Part 1 step 1 done. Part 1 step 2 started.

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
- The Google Drive connection for developerstgreen@gmail.com (steps come with Part 1 step 5).
- The price list (note 35) and the website (note 34).
- Torrent: days from the installation upload to the survey (default 7).
- DVVNL: where "Estimate paid" comes, the switch-on, the meter and the last 15% (defaults in
  `docs/build-15.md` section 1).
- Loan jobs: what the handover waits for; the rest of the bank process.
- Confirm that the Operations manager verifies, reverses and refunds money.
- Anjali's status card is built as proposed unless he says otherwise.
