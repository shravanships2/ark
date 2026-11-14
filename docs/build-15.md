# Build 15: the contract

Build 15 ships every note Bharat decided after Build 14 (2 Nov to 13 Nov 2026), the rest of sprint 3a,
the rest of sprint 3b that does not wait on the website, and the gaps Build 14 left. **What** each item
must do is in `docs/testing-notes.md` (a copy of `claude/arka-testing-notes.md`), by note number and
section; read the notes you are given in full. **This file** says who builds what, and the exact database
objects each part may rely on, since the parts are built side by side on branches from `build15`.

## 1. Scope

| Area | Items (docs/testing-notes.md) |
| --- | --- |
| Leads | Notes 23, 24, 25, 26, 27, 28, 30, 31, 32, 36; Anjali's status card ("Anjali and the Jobs section"); landmark and best time to call on the lead; survey photos kept and shown |
| Jobs | The Torrent and DVVNL steps ("12 Nov 2026: the job steps for Torrent and DVVNL", as updated on 13 Nov, 11:31 am); the bank loan job ("13 Nov 2026: the bank loan job"); notes 29, 39, 40, 41, 42, 49 |
| Roles | "13 Nov 2026: roles and their powers": CEO, Founder, Operations manager, Document coordinator; the "Shravan (Manager)" login archived |
| Owner's view | Notes 43 (Needs attention in two sides) and 44 (the Today feed) |
| Sprint 3a | Customers list and page; the location trail (note 46); offline field work (note 47); the Drive upload test |
| Sprint 3b | The lead intake endpoint for the website and Make.com, with ad tags (it stays off until its token is set) |
| Platform | One-tap updates (note 48); office hours and holidays in Settings; the Build 14 polish list (section 5.6) |

Not in this build, and why: push notifications (note 33, waits on Bharat's Firebase project); the website
and Meta forms themselves (34, the website); the price list and the quote at the site (35, Bharat's price
list); the installation calendar (38, later); the funnel and dashboards (45, sprint 3e). Moving photos to
Drive comes after the Drive test passes.

**Defaults taken where Bharat has not answered** (each one a setting or a recipe value he can change):

- Torrent survey: checked 7 days after the installation upload.
- DVVNL: "Estimate paid" stays where it is today, after the file is submitted; the plant is switched on
  in Solar ON after the net meter stage; the last 15% is collected before the handover, as on Torrent.
- Loan jobs: the handover waits for the customer's own share (margin money) when one is due, not for the
  bank's money; the bank file's "receipt" is the receipt of money the customer really paid (Arka makes no
  receipt for money not received).
- The Operations manager verifies, reverses and refunds money (Bharat: "all of that").
- Anjali's status card is built as proposed.

## 2. Rules for every part

Everything in `docs/build-14.md` section 1 still holds (English, no en or em dashes, words from the
glossary, the design system, live updates, plain error words, Build 14 phones keep working, ownership,
checks, never push to `main`). Also:

- **View everything is read only.** A holder of `view.all` with no other right sees every screen and
  every record, and no button that changes anything. Every new table's select policy also allows
  `private.can('view.all')`; no function's permission check counts `view.all`.
- **New tests never sign in as "Shravan (Manager)"**: that login is archived in this build. Use
  "Shravan (CEO)", the other team logins, or a person your test section adds.
- **Requirements win over this file's wording** where they differ in behaviour; names, parameters and
  returned keys here win over the notes.

## 3. Parts and file ownership

| Part | Owns |
| --- | --- |
| base (done) | `docs/build-15.md`, `docs/testing-notes.md`, `supabase/migrations/20261114080000_build15_base.sql`, `app/pubspec.yaml`, `tool/platforms.sh`, `.github/workflows/*`, `app/lib/core/data/offline.dart` (its public names), `app/lib/core/data/live.dart` |
| db-platform | `supabase/migrations/20261114090000_roles_and_reach.sql`, `supabase/functions/drive/`, `docs/ACCOUNTS.md` (the Drive steps), its tests and SCHEMA.md parts |
| db-jobs | `supabase/migrations/20261114100000_job_process.sql`, its tests and SCHEMA.md parts, the jobs part of `supabase/demo/demo_data.sql` |
| db-leads | `supabase/migrations/20261114110000_leads_and_quotes.sql`, `supabase/functions/lead-intake/`, `supabase/functions/retention/`, its tests and SCHEMA.md parts, the leads part of the demo data |
| app-leads | `app/lib/modules/leads/*` |
| app-jobs | `app/lib/modules/jobs/*`, a new `app/lib/modules/outside/*` (outside work and trips) |
| app-platform | `app/lib/modules/settings/*`, `people/*`, `attendance/*`, a new `customers/*`, `shared/more_screen.dart`, `app/lib/core/ui/*` (the polish list only) |
| app-day | `app/lib/modules/my_day/*`, `home/*`, `calls/*`, new `location/*` and `updates/*`, `app/lib/app/*` (shell, router, app, main), `app/lib/core/data/offline.dart` (the inside) |

The app parts add routes only through their module's routes list. The base already made the new modules'
lists, empty and wired into the router: `outsideRoutes` (`modules/outside/outside_routes.dart`, app-jobs),
`customersRoutes` (`modules/customers/customers_routes.dart`, app-platform), `locationRoutes` and
`updatesRoutes` (app-day). The routes for the new pages: `/outside`, `/customers`, `/customers/:id`.

### 3.1 Shared code in the base

- `app/lib/core/data/offline.dart`: `OfflineCache.put/get` and `Outbox.register/add/flush/dismiss/
  filesFolder/waiting`, `isOfflineError`, `offlineCacheProvider`, `outboxProvider`. A module registers a
  sender for its kind at start (app-jobs registers `job_step_done`, sending photos then the call).
- `Env.build` (`app/lib/app/env.dart`) is the build number; the release notes say "Build N".
- Packages added: `ota_update` (Android installs), `http` and `archive` (Windows updates).

## 4. Database contract

Times in UTC; office rules in India time. Every function is `security definer`, checks the signed-in
person and raises codes; existing signatures keep working.

### 4.0 Base (done, migration 20261114080000)

Rights `view.all` ("View everything (read only)") and `tasks.give` ("Give tasks and plan trips"). Role
names: `owner` is shown as CEO, `manager` as Operations manager. New role `founder` (Founder): `view.all`,
`attendance.view_all`, `attendance.approve`. `tasks.give` on `owner`, `manager`, `doc_coordinator`.
New kinds: tasks `issue`, `check`, `message`; timeline `issue`, `wait`, `given`, `trip`, `message`;
documents `digital_approval_letter`, `feasibility_approval`, `e_token`, `acknowledgement_letter`,
`empanelment_letter`, `pre_photo`, `post_photo`, `jcr`, `margin_receipt`; recipe `applies_to` `torrent`.

### 4.1 db-platform (migration 20261114090000_roles_and_reach.sql)

- **Operations manager** (`manager`) rights become: `jobs.all`, `jobs.reopen`, `jobs.loans`, `loans.files`,
  `documents.view`, `customers.edit`, `money.all`, `money.view`, `money.refund`, `attendance.view_all`,
  `attendance.approve`, `tasks.give`. It loses `leads.all` and `leads.assign`.
- **"Shravan (Manager)"**: his open tasks and job steps go to the CEO (the active `owner` holder), then
  the login is archived. In the tests, the manager's checks move to the CEO or to a test "Mukesh" with
  the Operations manager role.
- **View everything**: every existing select policy, on tables and storage buckets, also allows
  `private.can('view.all')`. Audit the functions that serve reads with their own checks and list in
  SCHEMA.md which ones db-leads and db-jobs must open to `view.all` (they own those functions).
- **Customers** (sprint 3a): view `customer_list` (security invoker), one row per won lead: `lead_id`
  (the customer's id), `name`, `phone`, `area`, `address`, `discom`, `consumer_no`, `pay_way`, `job_id`
  (the latest job), `job_no`, `stage`, `stage_name`, `state`, `jobs` (count), `money_due`, `won_at`,
  `last_activity_at`, `referred_leads`, `open_tickets`.
- **Places** (for naming location stops): table `places (id, kind, name, lat, lng, radius_m, active)`,
  kinds `office`, `discom`, `bank`, `other`; `place_save(p_place uuid, p_kind text, p_name text, p_lat
  float8, p_lng float8, p_radius_m int, p_active boolean = true)` returns places, `settings.edit`.
- **Location trail** (note 46): table `location_stops (id, staff_id, day, lat, lng, place_name,
  place_kind, place_id, lead_id, arrived_at, left_at)`; table `staff_location (staff_id pk, last_at,
  lat, lng, place_name)`. `location_sync(p_stops jsonb, p_now jsonb = null)` returns int (your own
  closed stops `[{lat, lng, arrived_at, left_at, area}]`, and your position now `{lat, lng, at}`; the
  place name comes from `places`, then a lead's site within 100 m, else `area`); only while you are
  checked in and tracked. `location_day(p_staff uuid, p_day date)` returns the stops; `team_last_seen()`
  returns `(staff_id, name, last_at, place_name, checked_in, silent)` for holders of
  `attendance.view_all` or `view.all`. Cron: stops older than 7 days deleted nightly; every 10 minutes a
  checked-in tracked person silent for 20 minutes gives one `phone_silent` notification an hour to the
  holders of `attendance.approve`.
- **Drive upload test** (sprint 3a): edge function `drive`: `{"action":"status"}` says whether the
  connection secrets are set; `{"action":"test"}` (a signed-in holder of `settings.edit`) uploads a small
  text file to the folder `DRIVE_FOLDER_ID` with the OAuth refresh token of developerstgreen@gmail.com
  (`GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GOOGLE_REFRESH_TOKEN`) and returns its link. The steps to
  make these secrets go in `docs/ACCOUNTS.md`; the secrets go in GitHub, never in code or chat.

### 4.2 db-jobs (migration 20261114100000_job_process.sql)

- **Recipe mechanics**: `job_step_recipe` gains `after_keys text[]` (the step starts when these steps are
  done or not on the job: its task is made then and its due days count from then), `place text`
  (`torrent_office`, `dvvnl_office`, `bank`, `pm_portal`, `jansamarth`, null), `wait_days int` (a check
  step's first check, in days). `applies_to` `torrent` means a Torrent job. A step whose role has no
  active holder goes to the CEO.
- **The recipes**: the Torrent, DVVNL and loan steps exactly as in the notes, with the defaults of
  section 1. Running jobs are re-laid carefully (no step done before is lost; moved steps keep their
  state; new steps join jobs that have not passed their stage).
- **Proof type `checklist`**: `{"key", "label", "type": "checklist", "required", "items": [{"key",
  "label", "document_kind"}]}`; the value is the array of ticked item keys; required means every item
  ticked. The DVVNL file and the bank file use it.
- **Waits** (note 41): `job_steps` gains `waiting_on`, `wait_since`, `wait_days`, `next_check_on`. A
  check step's wait starts when it becomes current; its task (kind `check`) is due on `next_check_on`.
  `job_step_check(p_step uuid, p_answer text, p_note text = null, p_next_on date = null, p_issue jsonb =
  null)` returns job_steps; answers `waiting` (needs `p_next_on`), `issue` (`p_issue` as `issue_raise`),
  `done`, `rejected` (loan status: the application steps open again with the reason). Each check writes
  a `wait` line.
- **Issues** (note 42): table `issues (id, job_id, step_id, source, type, note, photos, raised_by,
  raised_at, fixer_id, due_on, holds_step, status, resolved_by, resolved_at, resolution_note,
  resolution_photos)`; sources `bank`, `discom`, `portal`, `customer`, `ours`; types `document_missing`,
  `document_wrong`, `eligibility`, `co_applicant`, `lower_amount`, `connection_dues`, `other`.
  `issue_raise(p_job uuid, p_step uuid, p_source text, p_type text, p_note text, p_photos jsonb = '[]',
  p_fixer uuid = null, p_due_on date = null, p_holds boolean = true)`, `issue_give(p_issue uuid, p_to
  uuid, p_reason text)`, `issue_resolve(p_issue uuid, p_note text, p_photos jsonb = '[]')`,
  `issue_cancel(p_issue uuid, p_reason text)`, each returning issues. The fixer gets a task of kind
  `issue`; a holding issue stops `job_step_done` (`issue_open`); resolving gives the step's owner the next
  task with a new check date.
- **Give to** (note 39): `task_give(p_task uuid, p_to uuid, p_reason text, p_scope text = 'task')`
  returns int (tasks moved); reasons `going_there`, `free_today`, `away`, `busy`, `knows_officer`,
  `other`; scopes `task`, `job_bank`, `job_discom`; only `tasks.give` holders. A job step's owner moves
  with its task. A `given` line; `task_given` notifications to both people.
- **Trips** (note 40): tables `trips (id, staff_id, place_key, place_name, day, status, created_by,
  created_at)` and `trip_tasks (trip_id, task_id)`. `outside_work(p_staff uuid = null)` returns
  `(task_id, job_id, job_no, customer, step_id, step_title, place_key, place_name, carry, due_at,
  waiting_days, owner_id, owner_name, trip_id)`; place keys `torrent_office`, `dvvnl_office`,
  `bank:<bank>|<branch>`, `pm_portal`, `jansamarth`. `outside_along(p_task uuid)` returns the other open
  tasks at the same place. `trip_plan(p_staff uuid, p_place_key text, p_day date, p_tasks uuid[])`
  returns trips (your own tasks: anyone; anyone else's: `tasks.give`, which gives them for the trip);
  `trip_done(p_trip uuid)` returns trips.
- **Job team** (note 29): `job_set_installation_lead(p_job uuid, p_staff uuid)` returns job_people
  (`jobs.all`); installation steps go to the job's installation lead. `job_team(p_job uuid)` returns
  `(stage, stage_name, role_key, staff_id, staff_name, source)` with `source` `job`, `rule` or `ceo`.
- **Anjali's status card**: `lead_job_status(p_lead uuid)` returns `(job_id, job_no, stage, stage_name,
  now_text, owner_id, owner_name, owner_phone, next_on)` for anyone who sees the lead;
  `job_message(p_job uuid, p_text text)` returns tasks (a `message` task for the owner of the job's
  current step, and a `message` line), for anyone who sees the job or its lead.
- **Jobs side of Needs attention** (note 43): `job_attention()` returns `(kind, job_id, job_no, customer,
  step_id, step_title, owner_id, owner_name, due_at, late_days, detail)`; kinds `step_late`,
  `wait_overdue`, `issue_open`; for `jobs.all`, `view.all` and `tasks.give`.
- **Running jobs** (note 49): `job_import(p_lead uuid, p_stage text, p_won jsonb, p_receipts jsonb =
  '[]', p_note text = null)` returns jobs (`settings.edit`): the job starts at `p_stage`; earlier steps
  are skipped as "Done before Arka"; `p_won` holds what `lead_mark_won` takes; each receipt as
  `receipt_record` takes it plus `received_on`.

### 4.3 db-leads (migration 20261114110000_leads_and_quotes.sql)

- **What the customer said** (note 24): `lead_next_proposal(..., p_said text = null)` with `wants_visit`,
  `thinking`, `call_later`, `not_interested`; `lead_log` keeps `p_details.said`.
- **Missing answers** (note 25): `lead_list` gains `missing text[]` (qualification answers still empty).
- **Technical check alongside the quote** (note 26): `lead_list` gains `check_id`, `check_at`,
  `check_owner_name`, `check_late`; `quotes.before_check boolean`; a check result of
  `feasible_with_changes` gives the lead's owner a quote task "Revise the quote" with the changes;
  `needs_attention` kind `check_late`.
- **Limits** (note 27): `settings.crm.sla` gains `quote_late_minutes` and `check_late_minutes` (540 each,
  one working day); `settings_update` accepts them (db-leads owns `settings_update` in this build).
- **Names** (note 28): `lead_list` gains `next_owner_name`.
- **Quote files** (note 30): `quote_attach(p_quote uuid, p_path text)` returns quotes; files in
  `lead-files` under `<lead id>/quotes/`, PDF or photo.
- **Quote numbers** (note 31): `quotes` gains `option text`, `revision int`, `replaces uuid`, `changes
  text`, `state text` (`current`, `replaced`, `booked`); `quote_add(..., p_option text = null, p_replaces
  uuid = null)`; new numbers read `Q-0118`, `Q-0118 A`, `Q-0118 R2`; old quotes keep theirs.
- **Make the quote** (note 32): `tasks.progress text` on quote tasks; a requirement changed after a sent
  quote brings the quote task back as "Revise the quote".
- **Documents before booking** (note 36): `documents.lead_id`, `job_id` nullable (one of the two set);
  `lead_document_add(p_lead uuid, p_kind text, p_path text)` returns documents, `lead_document_remove(p_doc
  uuid)`; a lead's documents join its job when the job is made; documents and photos of leads that never
  booked are erased 12 months after their last activity (the edge function `retention`, run nightly).
- **Today feed** (note 44): `today_feed(p_since timestamptz = null, p_staff uuid = null, p_limit int =
  200)` returns `(at, kind, staff_id, staff_name, lead_id, job_id, title, line)` for `view.all` holders
  and the CEO.
- **Lead fields**: `leads.landmark`, `leads.best_time` (through `lead_update`, in `lead_list`).
- **Survey photos**: kept in `lead-files` under `<lead id>/survey/`, their paths in `surveys.photos`.
- **Lead intake** (sprint 3b): `lead_intake(p jsonb)` returns jsonb, for the service role only: a new lead
  with the telecaller, or an enquiry on the open lead with that number; keys `name`, `phone`, `area`,
  `source`, `campaign`, `ad`, `utm`, `form`. Edge function `lead-intake` (POST, header `x-arka-token`
  equal to the secret `LEAD_INTAKE_TOKEN`; off while the secret is unset).
- **View everything**: `my_day`, `needs_attention` and `lead_list.access` (`view` for `view.all`) open to
  it.

### 4.4 Who owns which shared object

db-platform: `roles` rights, the select policies of every table that exists before this build, storage
policies, `staff` changes, `customer_list`, `places`, `location_*`, `team_last_seen`. db-jobs: the recipe
(rows and columns), `step_fits`, `step_owner_for`, `first_with_role`, `job_step_*`, `job_next_stage`,
`lead_mark_won`, money and loan functions, `issues`, `trips`, `task_give`, `outside_*`, `job_team`,
`job_attention`, `lead_job_status`, `job_message`, `job_import`. db-leads: every lead function,
`lead_list`, `my_day`, `needs_attention`, `today_feed`, quotes, requirements, site checks, `documents`
columns, `settings_update`, `lead_intake`. A part that needs a change in another's object writes it in
its report.

### 4.5 New error codes (each part may add more; list them in SCHEMA.md and the report)

`issue_open`, `next_check_required`, `not_a_check_step`, `not_an_outside_task`, `trip_not_open`,
`stage_unknown`, `quote_not_found`, `not_a_lead_document`, `not_tracked`, `not_checked_in`.

## 5. App parts

### 5.1 app-leads
Notes 23 to 28, 30 to 32, 36 on the lead page, the queues and Add a lead; Anjali's status card with
"Pass a message" on a won lead (`lead_job_status`, `job_message`); landmark and best time on Details;
survey photos taken into `lead-files` and shown; the Needs attention page in two tabs, Leads
(`needs_attention`) and Jobs (`job_attention`, shown to its readers); read only for `view.all`.

### 5.2 app-jobs
The Torrent, DVVNL and loan steps as the recipe gives them, with the checklist field (each item with "in
Arka" when the job has that document), waits and checks (Waiting with a new date in one tap, Issue, Done,
Rejected on the loan status), issues (raise, give, resolve), Give to with one-tap reasons, the loan track
from the new steps, the Team section with the installation lead pick (29), Add a running job (49); a new
`outside` module: Outside work grouped by place, Plan a trip with one carry list, "take along" hints;
step Done through the outbox when offline (`Outbox`, kind `job_step_done`, photos kept on the phone until
sent); read only for `view.all`.

### 5.3 app-platform
Roles and People for the new roles and rights (the Founder, the Operations manager, the locks); the
proof editor's checklist field; Settings: office hours and holidays, the new Needs attention limits,
places, the Drive test button; attendance approvals by the CEO, the Operations manager and the Founder;
a new `customers` module: list (search, filters) and the customer page (contact, connection, jobs with
stage, documents, money, service, referrals); More entries for Customers and Outside work; the core/ui
polish list (5.6); read only for `view.all`.

### 5.4 app-day
My Day and Home: the new task kinds (`issue`, `check`, `message`) with their rows and routes, a job step
task opening its step sheet, the Today feed for the CEO and the Founder on Home, the Needs attention card
with both sides; the shell: tabs by rights (the Operations manager has no Leads tab; the Founder sees
every tab read only) and the new modules' routes; the location trail (`location`: tracked people only,
from check-in to check-out, stops not dots, batches, the foreground notification, `location_sync`, the
CEO's "last seen" and day of stops); one-tap updates (`updates`: reads the "Latest test build" release on
GitHub, compares "Build N" with `Env.build`, installs with `ota_update` on Android, and on Windows
downloads the zip, unpacks it beside the app and restarts into it); offline: the inside of
`core/data/offline.dart`, My Day and the day's jobs from the cache with a "Saved on this phone, 10:42 am"
line, and a "N waiting to send" mark.

### 5.5 Screens
There are no new boards: build in the look of the existing boards and the design system, phone and
Windows. Each part adds screenshot tests for every new screen.

### 5.6 The Build 14 polish list (app-platform, core/ui)
Fields: no green outline around the text when focused (`ArkaFieldText`, `ArkaInput`, `ArkaTextArea`,
search fields); `ArkaFieldText` takes input formatters; `ArkaIcons` gains office (a door), battery and a
ringing bell; `ArkaQuickAction` has a disabled look; `sub`, `caption` and `tiny` use the board's
letter spacing (-0.006em); `ArkaButton` never cuts its words.

## 6. Merge and release

db-platform, db-jobs, db-leads into `build15`, then a fix-up migration (`20261114130000_build15_fixups.sql`)
for what the parts could not see of each other; `node supabase/tests/run.mjs` and
`python3 tool/rpc_check.py` with 0 problems; then the app parts; CI with `[native]`; one merge to `main`;
the testing list to Bharat.
