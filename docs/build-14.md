# Build 14: the contract

Build 14 ships every fix and decision from the testing notes of 2 Nov 2026 (notes 2 to 22,
`claude/arka-testing-notes.md` in the project) and the approved Leads rework (the boards in
`design/boards`, listed in section 6). It is built in parts, side by side, on branches from `build14`, and
merged into `build14` before one merge to `main`. This file is the contract between the parts: the
database objects each app part may rely on, who owns which files, and what each part delivers.

## 1. Rules for every part

- **Words.** English only. No en or em dashes anywhere (code, comments, strings, SQL, docs); use commas,
  colons or parentheses. Sentence case. One term per idea, from the glossary below. The app never shows
  a database value (`pencilled`, `later`, `not_a_fit`): every value has its words in the module's
  `*_words.dart`.
- **Glossary (note 19).** Internal values stay as they are; only the words change.

  | Value or old words | Shown as |
  | --- | --- |
  | `pencilled` ("Pencilled in") | Tentative ("Held for Aryan, not confirmed yet") |
  | `confirmed` | Confirmed |
  | status `later` ("Later") | Nurture |
  | status `not_a_fit` ("Not a fit") | Disqualified |
  | `dots` ("Interest dots") | Lead score (0 to 5) |
  | Next step | Next action |
  | `talked` | Connected |
  | Not needed on this job | Not applicable, with a reason |
  | if needed | Optional |
  | Fix tasks (after the quality check) | Snags |
  | Token | Booking amount |
  | The customer's balance above the loan | Margin money |
  | The bank's first and second payment | Loan disbursement 1, Loan disbursement 2 |
  | Note / Log call buttons | One Log button (type first) |

- **Look.** Screens use the components in `app/lib/core/ui` (see `UI.md`) and match the boards. Phone
  boards are 390 px wide, Windows boards 1366 px. Icon tiles keep today's kinds and colours (section 6.6).
- **Live.** Every provider that shows database rows calls `watchLive` (section 3.1) with the tables it
  reads. No screen needs a pull to show a change made on another device.
- **Errors.** Every new error code in section 4 gets plain words in its repository's `explain()`.
- **Old phones keep working.** Build 13 phones run against the new database until they update, so the
  database keeps every existing function signature working (new parameters are added at the end with
  defaults; old functions stay as wrappers).
- **Ownership.** A part changes only the files it owns (section 2). If another part's file must change,
  say so in the final report; do not edit it.
- **Checks.** Database parts: `node supabase/tests/run.mjs` passes, with new tests for every rule here.
  App parts: work on a branch named `check/<part>`, run `bash tool/ci_check.sh` (analyze, tests,
  screenshots); no analyzer errors or warnings in your files; screenshot tests for your boards in
  `app/test/screenshots/<part>_shots_test.dart`, compared with `python3 tool/compare.py`. Also check:
  `grep -rnP "[\x{2013}\x{2014}]" <your files>` finds nothing.
- **Never push to `main`.** Only the merge at the end goes there (it applies the migrations to the test
  database and releases the apps).

## 2. Parts and file ownership

| Part | Owns |
| --- | --- |
| base (done in the first commit) | `docs/build-14.md`, `design/boards/*` (new boards), `app/pubspec.yaml`, `tool/platforms.sh`, `.github/workflows/check.yml`, `app/lib/core/data/live.dart`, `app/lib/core/data/photos.dart`, `app/lib/core/contact.dart`, the public API of `app/lib/modules/calls/call_tracker.dart`, `app/lib/modules/leads/leads_routes.dart` |
| db-leads | `supabase/migrations/20261103090000_lead_access.sql`, `supabase/migrations/20261103100000_calls_and_follow_ups.sql`, tests for them in `supabase/tests/run.mjs`, the leads, calls, tasks, My Day and people-rights parts of `supabase/SCHEMA.md`, the leads part of `supabase/demo/demo_data.sql` |
| db-jobs | `supabase/migrations/20261103110000_steps_and_money.sql`, `supabase/migrations/20261103120000_people_and_places.sql`, their tests, the jobs, money, settings and people parts of `SCHEMA.md`, a section at the end of `demo_data.sql` headed `-- Build 14: jobs and money` |
| leads-page | everything in `app/lib/modules/leads/` except the files of leads-queue; the new lead page files; `app/lib/modules/leads/MODULE.md` |
| leads-queue | `leads_screen.dart`, `lead_add_screen.dart`, `needs_attention_screen.dart`, and new files named `leads_queue_*.dart` or `lead_add_*.dart` in `app/lib/modules/leads/` |
| calls-day | `app/lib/modules/calls/*` (keeping the public API of `call_tracker.dart`), `app/lib/modules/my_day/*`, `app/lib/modules/home/*`, `app/lib/app/shell.dart`, `app/lib/app/app.dart`, `app/lib/main.dart`, entries in `app/lib/app/router.dart` |
| jobs-money | `app/lib/modules/jobs/*` |
| settings-people | `app/lib/modules/settings/*`, `app/lib/modules/people/*`, `app/lib/modules/attendance/*`, `app/lib/modules/shared/more_screen.dart` |

Each app part also owns its tests (`app/test/<part>_test.dart`, `app/test/screenshots/<part>_*`).
Shared test fakes (`test/screenshots/fakes.dart`, `shots.dart`) may be extended by adding, not by
changing what is there.

## 3. Shared code (already in the base commit)

### 3.1 Live updates: `app/lib/core/data/live.dart`

- `liveHubProvider`: one Realtime channel for the signed-in person on `liveTables` (row security applies).
  Sends `LiveChange.resync()` when the app comes back to the front and after a reconnect.
- `watchLive(Ref ref, Set<String> tables, {bool Function(LiveChange)? where})`: call it first in a
  provider body; the provider reloads itself 0.4 s after a matching change. `change['lead_id']` reads a
  column of the new row (or the old row on a delete). Example for one lead:
  `watchLive(ref, {'leads','tasks','timeline','survey_bookings','quotes','call_records'}, where: (c) => c['lead_id'] == id || (c.table == 'leads' && c['id'] == id));`
- Pull to refresh still works: `ref.read(liveHubProvider).resync()` reloads every live screen.

### 3.2 Contact: `app/lib/core/contact.dart`

`tenDigits`, `spacedPhone`, `openDialer` (untracked), `openWhatsApp(phone, text:)`, `openMaps(lat:, lng:,
query:)`, `fillTemplate(template, {'name': ..})`. Each opener returns false when the device cannot open
it; then show the number or text with a Copy button.

### 3.3 Photos: `app/lib/core/data/photos.dart`

`canTakePhoto` (Android), `pickPhoto(camera:, maxSide: 1600)`, `uploadPhoto(bucket:, path:, jpeg:, lat:,
lng:)` returning `StoredPhoto` (`path`, `at`, `lat`, `lng`; `toJson()` is the value saved in the
database), `photoName('receipt')`, `signedPhotoUrls(bucket, paths)`. Buckets: `lead-files`
(`<lead id>/<name>.jpg`) and `job-files` (`<job id>/steps/<step id>/<name>.jpg`, `<job id>/money/<name>.jpg`).

### 3.4 Calls: `app/lib/modules/calls/call_tracker.dart`

Public API (calls-day completes the inside, never changes these names):
`callTrackerProvider`, `CallTracker.canDial`, `CallTracker.dial(phone:, leadId:, taskId:)` returning
`Future<bool>` (false on Windows: show the number), `CallTracker.pending` (`ValueNotifier<CallEnded?>`),
`CallTracker.takeFor(leadId)`, and `CallEnded` (`leadId`, `taskId`, `callId`, `phone`, `startedAt`,
`seconds`, `answered`).

The loop: the lead page's Call calls `dial`. On return to Arka the tracker reads the call log, saves the
call (`calls_sync`) and sets `pending`. A mounted lead page for that lead takes it (`takeFor`) and opens
the outcome sheet; if none takes it within half a second, the shell opens `/leads/<id>?call=<callId>`.
The lead page opened with `callId` loads that `call_records` row and opens the outcome sheet once.

### 3.5 Routes

`/leads/attention` (Needs attention, leads-queue) and `/leads/:id?call=<id>` (leads-page) are in
`leads_routes.dart`. `callsRoutes` (calls-day) is in the shell.

## 4. Database contract

Times are `timestamptz` in UTC; office rules use India time (`settings.attendance`). "Works the lead"
below means lead access `full` (4.1). Every function is `security definer`, checks the signed-in person,
and raises the codes listed (the app maps them). Existing functions keep their signatures.

### 4.1 Lead access and per-person rights (db-leads, migration `20261103090000_lead_access.sql`)

**Rights.** `public.rights` gains `scope text not null default 'role'` (`role` or `person`). New rows:

| key | area | scope | label | detail |
| --- | --- | --- | --- | --- |
| `leads.new` | leads | role | New leads | Every new and unassigned lead comes to you first, and you give it to an executive |
| `leads.watch` | leads | person | Watch the sales team's leads | Every lead of the people who work leads, read only, with Remind, Help when asked and Give to someone else |
| `tasks.watch` | team | person | Watch the sales team's tasks | Their tasks from leads and from jobs, their day and their end of day report |

`leads.sales_team` and `team.follow` go: the Telecaller role gets `leads.new` in place of
`leads.sales_team`; everyone who held `team.follow` through a role gets `tasks.watch` as a person right,
and everyone who held `leads.sales_team` gets `leads.watch` (Anjali keeps today's view, both switches on).
Every function that checked the old two checks the new ones. `role_save` refuses `person` rights
(`unknown_right`). The role editor lists only `role` rights.

**Per-person rights.** Table `staff_rights (staff_id uuid references staff, right_key text references
rights(key), given_by uuid, given_at timestamptz default now(), primary key (staff_id, right_key))`,
readable by every active staff member, written only by:

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `staff_set_right(p_staff uuid, p_right text, p_on boolean)` | void | `people.manage` | Switches a `person` right on or off (`unknown_right` for a role right, `not_staff`) |

`private.can(right)` (and any helper that asks whether some other person holds a right) counts role
rights and person rights.

**Owner keeps rights (note 3).** `rights.owner_locked boolean not null default false`, true for
`leads.all`, `jobs.all`, `money.all`, `people.manage`, `settings.edit`; `role_save` refuses dropping one
from the owner role (`owner_keeps_rights`). `role_save` and the `rights` table belong to db-leads alone.

**Lead access.** `private.lead_access(p_lead) returns text`:

- `full`: `leads.all`; or the owner; or a helper (`lead_helpers`); or the person an open help request on
  the lead is addressed to; or the owner of an open task on the lead (any kind but `site_check`),
  including a task they cover today (4.2, leave cover); or, while the lead has no owner (`owner_id` null),
  its telecaller (`telecaller_id`) or anyone holding `leads.new`.
- `watch`: holds `leads.watch` and the lead's owner works leads (holds `leads.assigned` or `leads.new`),
  for open and closed leads.
- `site`: holds `site_checks.do` and a technical check on the lead is given to them (as today).
- otherwise null. Being the telecaller gives nothing once the lead has an owner.

`can_see_lead(p_lead, p_full)`: `p_full` true for `full` or `watch`; false for any level. Row security on
leads, timeline, tasks, visits, quotes, requirement lines, help requests, enquiries and call records reads
it, so watchers read everything on a lead. Every function that changes a lead requires `full`, except
`lead_remind` (full or watch) and `lead_assign` (`leads.assign` with any access). Audit every existing lead
function for this.

**Tasks.** `can_see_task`: your own, helper or cover; tasks of leads you can see (full or watch); tasks of
jobs you can see; and with `tasks.watch`, every task (lead or job) whose owner works leads. Seeing a job
task does not open its job.

**Jobs for the telecaller (note 2).** A `job_people` row with role `telecaller` no longer lets anyone see
the job. New:

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `lead_jobs(p_lead uuid)` | table(`job_id` uuid, `job_no` text, `stage` text, `stage_name` text, `state` text, `can_open` boolean) | lead access full or watch | The job made from the lead, for the line "Won · Job 1043 · Installation" |

**Every new lead lands with the telecaller (note 21).** `lead_create` keeps its signature. `p_owner` is
honoured only from someone holding `leads.assign` or `leads.all`; otherwise the lead has no owner and its
`telecaller_id` is the person adding it when they hold `leads.new`, else `settings.crm.default_telecaller`
when that is an active `leads.new` holder, else the active `leads.new` holder with the fewest open
unassigned leads. Their first call task is made as today. When the person adding it is not that
telecaller they get no access; the timeline line says who added it, and the telecaller gets a
`new_lead` notification. Test: an executive adding a lead, or an unassigned lead, is invisible to every
executive (leads, lead_list, timeline, tasks) until `lead_assign` gives it to him.

**Live feed.** Add these tables to the `supabase_realtime` publication when it exists (guard with
`pg_publication`, skip tables already in it): every table in `liveTables` (section 3.1) except
`call_records` and `enquiries`, which the next migration adds.

### 4.2 Calls, follow-ups and queues (db-leads, migration `20261103100000_calls_and_follow_ups.sql`)

**Settings `crm`** gains (merged in, existing keys kept):

```json
{
  "default_telecaller": null,
  "quote_valid_days": 15,
  "calls": {"min_talk_seconds": 20, "redial_minutes": 15, "settle_time": "20:30"},
  "cadences": {
    "speed_to_lead": {"retry_hours": [1, 3], "days": [1, 3, 7], "nurture_days": 30, "rounds": 2},
    "qualification": {"days": [2, 5, 10]},
    "visit_confirmation": {"minutes_before": 60, "retry_minutes": 10},
    "proposal": {"days": [1, 3, 7, 15]},
    "nurture": {"whatsapp_days_before": 2}
  },
  "limits": {"attempts_per_day": 3, "min_gap_minutes": 60, "whatsapp_quiet_from": "21:00", "whatsapp_quiet_to": "08:00"},
  "sla": {"first_call_minutes": 30, "attempt_overdue_minutes": 120, "outcome_missing_minutes": 30},
  "whatsapp": {
    "intro": "...", "bill_ask": "...", "documents_list": "...", "visit_confirm": "...",
    "quote_follow_up": "...", "nurture": "...", "referral_ask": "..."
  }
}
```

The WhatsApp texts are short, polite English with `{name}` (customer), `{staff}`, `{company}`,
`{visit}` (day and time), `{quote_no}`, `{valid_until}`; `documents_list` lists Aadhaar, PAN, the latest
bill, the bank passbook or a cancelled cheque, and roof access; `bill_ask` asks for a photo of the latest
electricity bill; `referral_ask` asks for neighbours or relatives who may want solar.

**Columns.**

- `leads.bill_photo_path text`. Bucket `lead-files` (private, made here): `<lead id>/<name>.jpg`, read by
  whoever sees the lead (full or watch), uploaded by whoever works it.
- `tasks`: `action text` (`call` `whatsapp` `site_visit` `office_meeting` `quote` `other`; filled for every
  lead task from its kind), `cadence text` (`speed_to_lead` `qualification` `visit_confirmation`
  `proposal` `nurture`), `cadence_step int`, `cadence_of int`, `tries int not null default 0` (unanswered
  tries counted from the call log), `moved int not null default 0`, `cover_id uuid` and
  `cover_until timestamptz` (leave cover), `call_id uuid` (the call that closed it).
- New task kinds: `whatsapp`, `meeting`, `find_number`.
- `quotes.valid_until date`: set when a quote is sent (`sent_at` day plus `quote_valid_days`).
- `staff.backup_id uuid references staff`.
- New timeline kinds: `whatsapp`, `office_visit`, `enquiry`, `reminder`, `next_action`. New call result:
  `missed` (a call from the customer that nobody answered).
- New notification kinds: `new_lead`, `missed_call`, `reminder`, `enquiry`, `covering`.

**Table `call_records`** (added to the live feed):

| column | type | notes |
| --- | --- | --- |
| id | uuid pk |  |
| staff_id | uuid not null | whose phone |
| lead_id | uuid | the lead of the number (or the lead the call was dialled for) |
| job_id | uuid | for a won customer's number |
| task_id | uuid | the task it was dialled for |
| phone | text not null | 10 digits |
| direction | text not null | `outgoing` `incoming` `missed` `rejected` |
| started_at | timestamptz not null |  |
| seconds | int not null default 0 | talk time |
| sim | text | the phone's SIM label or account id |
| source | text not null | `arka` (dialled from Arka) or `dialpad` (found in the call log) |
| device_id | text not null | the call log entry's id; unique with staff_id |
| status | text not null | `to_log` (needs an outcome), `try` (unanswered or under the talk line), `missed`, `grouped` (part of a conversation whose first call carries the outcome), `logged`, `unlogged` (the day ended without an outcome) |
| conversation_id | uuid | the first call of a conversation (redial within `redial_minutes`) |
| timeline_id | uuid | the line that holds its outcome |
| created_at | timestamptz default now() |  |

Readable by its `staff_id`, by `leads.all`, and by whoever sees the lead (full or watch). Written only
by the functions below.

**Table `enquiries`**: `id`, `lead_id` not null, `source` text not null, `campaign`, `ad`, `utm` jsonb,
`referrer_customer_id`, `referrer_name`, `form_answers` jsonb, `note`, `created_by`, `created_at`. The
first enquiry of every lead is made by `lead_create` (and backfilled for existing leads).

**Functions.**

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `lead_log(p_lead uuid, p_kind text, p_result text = null, p_note text = null, p_tags text[] = '{}', p_details jsonb = '{}', p_next jsonb = null, p_task uuid = null, p_call uuid = null)` | timeline | works the lead | The one way to record what happened: the outcome sheet after a call and the Log sheet. See below |
| `lead_next_proposal(p_lead uuid, p_result text = null, p_task uuid = null)` | jsonb | works the lead | What the cadence proposes after this outcome. See below |
| `task_move(p_task uuid, p_at timestamptz, p_reason text, p_owner uuid = null)` | tasks | the task's owner, helper or cover; `leads.assign`; `leads.all` | Moves a follow-up with a reason (`reason_required`, `next_step_in_past`); a new owner needs `leads.assign`. Visit tasks move with `survey_move` (`use_its_action`). Writes a `next_action` line (`detail`: `from`, `to`, `reason`) and counts `moved` |
| `lead_remind(p_lead uuid, p_note text = null)` | timeline | lead access full or watch | A `reminder` notification to the owner of the next action and a `reminder` line. Once an hour per person and lead (`reminded_recently`) |
| `lead_find_by_phone(p_phone text)` | table(`lead_id`, `name`, `area`, `stage`, `status`, `owner_id`, `owner_name`, `telecaller_name`, `can_open` boolean, `last_activity_at`, `job_no`) | anyone who may add leads | Every lead with this number (last 10 digits), newest first, for the duplicate card, even ones the person cannot open |
| `lead_add_enquiry(p_lead uuid, p_source text, p_details jsonb = '{}', p_note text = null)` | enquiries | anyone who may add leads | A repeat enquiry joins its lead (open or Nurture; `lead_closed` otherwise: reopen it). The next action's owner gets a `call_back` task due in `first_call_minutes` (unless an open call task is due sooner), an `enquiry` notification and an `enquiry` line |
| `lead_reopen(p_lead uuid, p_reason text, p_source text = null)` | leads | `leads.new`, `leads.assign` or `leads.all` | A Lost, Disqualified or Nurture lead opens again with no owner, with the telecaller, and a first call task (`lead_not_closed` for an open or won lead; `reason_required`) |
| `lead_set_bill(p_lead uuid, p_path text)` | leads | works the lead | The bill photo (`lead-files`); null takes it off |
| `calls_sync(p_calls jsonb)` | jsonb | any staff member, for their own phone | Saves call log entries; see below |
| `my_lead_phones()` | table(`phone`, `lead_id`, `job_id`, `name`, `line`) | any staff member | The numbers this person's phone may match: open and Nurture leads they see, and customers of active jobs they see. `line` is the caller card: "Quote sent · with Aryan · decides by Fri" |
| `my_calls_to_log()` | table(`call_id`, `lead_id`, `lead_name`, `phone`, `direction`, `started_at`, `seconds`, `calls` int) | yourself | Your conversations waiting for an outcome (`to_log`), newest first; settles your older ones first |
| `calls_settle()` | int | pg_cron at `settle_time` daily | `to_log` calls from before today become `unlogged` with a `call` line "Spoke 4 min, no outcome given" (`detail.unlogged`); `try` calls of Arka not yet in the timeline get their folded line |
| `needs_attention(p_staff uuid = null)` | table(`kind`, `lead_id`, `lead_name`, `task_id`, `call_id`, `owner_id`, `owner_name`, `due_at`, `late_minutes`, `detail`) | `leads.all` (everyone), `leads.watch` (the sales team and yourself), others (yourself) | SLA breaches: `first_call_late`, `attempt_overdue`, `outcome_missing`, `survey_unassigned`, `quote_late`, `no_next_action`, `unlogged_calls` (one row per person with the count today) |
| `staff_set_backup(p_staff uuid, p_backup uuid)` | staff | `people.manage` | The backup for leave cover; null clears (`not_staff`, `backup_self`) |
| `apply_cover()` | int | pg_cron every 15 minutes | Leave cover, below |

**`lead_log` in detail.**

- `p_kind`: `call` (a phone call: with `p_call` it is verified from the call log; without, logged by
  hand and not verified), `whatsapp_call` (never verified), `whatsapp` (a chat; `p_details.sent` lists
  what was sent, such as `brochure`, `quote`, `bill_ask`, `documents_list`), `site_visit` and
  `office_visit` (`p_details.met`: who was met), `note`.
- `p_result` for `call` and `whatsapp_call`: `talked` `no_answer` `busy` `switched_off` `call_back`
  `wrong_number` (`result_required`). Ignored for the other kinds.
- `p_details.answers`: lead fields answered on the call (`monthly_bill`, `monthly_units`, `own_house`,
  `sanctioned_kw`, `discom`, `pay_way`, `decider`, `decides_by`, `worry`, `roof_type`, ...), applied as
  `lead_update` does and recorded as one `details` line.
- `p_next`, the next action, one of:
  - `{"type": "call" | "whatsapp" | "office_meeting" | "quote", "at": timestamptz, "owner": uuid or null, "reason": text or null, "proposed": true | false}`.
    The task kinds are `follow_up` (`call_back` when the result is `call_back`), `whatsapp`, `meeting`,
    `quote` (the lead's one open quote task is reused). `proposed: false` means the person changed the
    proposal; then `reason` is required (`reason_required`). The new task takes the proposal's cadence,
    step and of. `type: "site_visit"` is refused (`use_its_action`): book the visit with `survey_book`
    first, then log with `p_next` null.
  - `{"close": "nurture", "until": date, "reason": text}`, `{"close": "lost", "reason": text, "note": text}`,
    `{"close": "disqualified", "reason": text}`: as `lead_mark_later` and `lead_mark_lost` do.
  - null, when another open task already carries the lead (for example the visit just booked).
- `p_task`: the task this answers; it closes with the outcome. `p_call`: one of your call records
  (`call_not_yours`, `call_logged`); it and the rest of its conversation become `logged`, and the line
  gets `verified` true and `detail` (`call_id`, `seconds`, `direction`, `source`).
- Rules as today: Connected on a New lead makes it Contacted; the lead score is worked out again; an open
  lead must be left with an open task (`next_step_required`).
- `lead_log_call` and `lead_add_note` stay, as wrappers of `lead_log`, for Build 13 phones.

**`lead_next_proposal` in detail.** Returns `{"type", "at", "owner", "owner_name", "cadence", "step",
"of", "label", "why"}` (label like "Follow-up 2 of 4 after the quote"; why like "No answer: next try in
1 hour, in office hours") or `{"close": "nurture", "until", "why"}` when a cadence runs out. Which cadence
by stage and status: `new` speed to lead; `contacted` without a visit qualification; `survey_booked`
visit confirmation (the visit tasks); `survey_done` without a sent quote the quote task; `quote_sent`
proposal (ends at the quote's `valid_until` with a quote task "Re-quote"); `later` nurture. No-answer
results take the next attempt; `talked` takes the next step of the stage (book the visit on new or
contacted: `type` `site_visit`; the next proposal follow-up on quote_sent); `call_back` takes the time the
person gives (the app asks). Times respect office hours, days off, `attempts_per_day`, `min_gap_minutes`
and the WhatsApp quiet hours.

**`calls_sync` in detail.** `p_calls` is an array of `{"device_id", "phone", "direction", "started_at",
"seconds", "sim", "from_arka", "lead_id", "task_id"}`; the phone sends only numbers it matched with
`my_lead_phones`. For each new entry (by `device_id`): the lead (given, else matched by phone among leads
the person sees, else a customer's job); the status: answered with `seconds` at or above
`min_talk_seconds` is `to_log`, other outgoing calls `try`, `missed` and `rejected` incoming calls
`missed`; a call within `redial_minutes` after the person's previous call with the same number joins its
conversation (`grouped`, and the first call stays `to_log` when either qualifies). A `try` not dialled
from Arka adds one folded `call` line (`detail.try` true) and counts `tries` on the lead's open call task
of that person. A `missed` call adds a `call` line with result `missed`, never folded, opens a `call_back`
task for the next action's owner due now (unless one is open) and a `missed_call` notification. Returns
`{"calls": [{"device_id", "call_id", "lead_id", "lead_name", "status", "seconds", "direction", "started_at"}]}`.

**Leave cover.** `apply_cover()` runs every 15 minutes on working days: for each active, tracked person
with a `backup_id` who has not checked in 60 minutes after office start, their open call tasks
(`first_call`, `follow_up`, `call_back`, `understand_call`, `call_before_visit`, `whatsapp`) due today or
late get `cover_id` = the backup and `cover_until` = the end of today, and the backup gets one `covering`
notification. Checking in ends the cover on that person's tasks. A cover is never carried to the next day.

**Quotes.** `quote_add` and `quote_mark_sent` set `valid_until`. Sending a quote starts the proposal
cadence: the owner's first follow-up on day 1 at `follow_up_time` (cadence `proposal`, step 1 of 4),
replacing any other open follow-up. A daily job closes the proposal cadence of a quote past
`valid_until` with no newer quote and makes the quote task "Re-quote: R-118 expired on 15 Nov".

**`my_day`** keeps its columns and adds: `action`, `attempt` (the cadence step), `cadence`,
`cadence_step`, `cadence_of`, `tries`, `cover_for` (the person whose task you cover today), `can_open`
(false for a job task whose job you cannot open), `source` (`lead` or `job`). Who: yourself; with
`tasks.watch` anyone who works leads; with `leads.all` anyone. Covered tasks are on the backup's day.

**`lead_list`** (the view) keeps its columns and adds: `next_task_id`, `next_action` (the `action` of
the next task), `next_kind`, `next_reason`, `next_is_late`, `next_cadence`, `next_cadence_step`,
`next_cadence_of`, `next_tries`, `enquiries` (count), `last_source`, `last_activity_at` (newest key
event), `visit_id`, `visit_at`, `visit_status`, `quote_no`, `quote_valid_until`, `access` (`full` or
`watch`), `bill_photo_path`, `owner_name`, `telecaller_name`.

### 4.3 Step proof, receipts and the DISCOM steps (db-jobs, migration `20261103110000_steps_and_money.sql`)

**Step proof (note 18).** `job_step_recipe.proof jsonb not null default '[]'`, copied to
`job_steps.proof` when a step is made; `job_steps.values jsonb not null default '{}'`. A proof field:

```json
{"key": "receipt_photo", "label": "Receipt photo", "type": "photo", "required": true, "min": 1,
 "unit": null, "options": null, "pattern": null, "locked": false}
```

`type` is `photo` `number` `text` `date` `choice` `yesno`. `min` is the photo count; `unit` labels a
number (`₹`, `kW`, `units`); `options` lists a choice; `pattern` checks a text (a regular expression);
`locked` marks a field Arka's own rules need (it cannot be removed or loosened). A photo value is a list
of `StoredPhoto` objects (`path`, `at`, `lat`, `lng`); `values.extra_photos` takes extra photos on any
step. The existing needs become locked fields: `portal_register` application number; `install` installed
kW (with the capacity check); `dcr_number` 16 digits; `net_meter` meter number and photo; `handover` the
signed sheet photo; and the rest of the "Job steps: keys and what they need" table. New default proof:
`estimate_paid` receipt photo, estimate number, amount (₹), date paid (note 16); `install` after photos
(at least 5: panels, inverter, earthing, ACDB, DCDB) and the inverter serial; `net_meter` the meter
photo.

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `job_step_done(p_step uuid, p_value text = null, p_note text = null, p_proof_path text = null, p_values jsonb = null)` | job_steps | as today | Checks every required proof field (`proof_missing`, with the field key as the error detail and its label as the hint, so the app says "Needs the receipt photo"); keeps the old `p_value` and `p_proof_path` working by mapping them onto the step's first text or number field and first photo field. Sets `undo_until` (now plus 30 seconds) |
| `job_step_undo(p_step uuid)` | job_steps | the person who did it, before `undo_until` (`undo_expired`) | Puts the job back exactly as before that Done: the step, its task, the tasks, notifications and timeline lines the Done made, any job field it set, any step the database did because of it. `undo_blocked` when anything else changed on the job since |
| `job_step_reopen(p_step uuid, p_reason text)` | job_steps | the person who did it while the job is in that stage and no other step of the stage was done after it; otherwise `jobs.reopen` | Back to to do with a reason (`reason_required`); its values move into the history line; its task opens again for the step's owner. A reopened step of a stage already passed can be done again (an exception to `step_not_now`) |
| `job_step_add(p_job uuid, p_key text, p_reason text)` | job_steps | `jobs.all`, the job's sales executive, or a holder of the step's role | Adds a conditional step by hand (`invalid_value` for a step without a condition, `already_on_job`) |
| `recipe_step_update(...existing..., p_kind text = null, p_proof jsonb = null)` | job_step_recipe | `settings.edit` | The kind changes only on the team's own steps (`built_in_step`); the proof list replaces the old one (`locked_field` when a locked field is removed or loosened); open copies take the new proof |
| `recipe_step_add(...existing..., p_proof jsonb = '[]')` | job_step_recipe | `settings.edit` | With its proof |

New role-scope right `jobs.reopen` (area jobs, "Reopen any step", "Take back a step done by mistake, at
any stage, with a reason"), given to the Owner and Manager roles. Every done, skip, reopen and add writes a `step` timeline line with `detail` (`step_id`, `recipe_key`, `action` `done` `skipped`
`reopened` `added`, `values`, `reason`); the step sheet reads its history from these lines.

Bucket `job-files` (private): read by whoever sees the job (`money/` paths: whoever sees its money),
upload by whoever sees the job. Path `<job id>/...` (`storage.foldername(name)[1]` is the job id).

**DISCOM corrections (note 15).** `job_step_recipe` gains `condition text` (`name_mismatch`,
`load_short`) and `start_stage text` (the stage from which the step can be done). New Arka steps in
`discom_approval`, before `discom_feasibility`, owned by the inventory manager (Pankaj), `start_stage`
`booking`, due 21 days:

- `name_correction` "Name correction at the DISCOM", condition `name_mismatch` (the bill is not in the
  applicant's name: `names_match` false on the lead or the survey). Proof: application number (text),
  fee receipt (photo), the new bill with the corrected name (photo).
- `load_enhancement` "Load enhancement at the DISCOM", condition `load_short` (`sanctioned_kw` below the
  planned kW: the booked quote's `system_kw`, else the requirement, else `suggested_kw`). Proof:
  application number, fee receipt photo, new sanctioned load (number, kW), the new bill (photo).

At Won the database adds each conditional step whose condition holds, with its task at once (the work
starts at booking, never before). Won no longer makes `fix` tasks for the name and load checks. The old
`discom_fixes` step is turned off for new jobs; open copies on running jobs are skipped with "Replaced by
Name correction and Load enhancement".

**Receipts ledger (note 13).** `collections` gains `kind text not null default 'milestone'` (`booking`
`advance` `margin` `loan_disbursement` `milestone` `variation` `refund`), `payer_name`, `reverses uuid`,
`reversed_by uuid`, `reverse_reason text`; `step_id` becomes nullable; `payer` (`customer` `bank`
`other`) and `job_id` are filled on every row; mode `demand_draft` joins (handled like a cheque).
`payment_steps` gains kind `variation`.

- **Allocation.** Per payer side (bank receipts to bank dues, the rest to customer dues): a receipt with a
  `step_id` clears that due first, then the oldest open dues in order; reversed receipts and cheques or
  drafts not cleared do not count; what is left is credit. `payment_steps.amount_paid` keeps meaning what
  it means. View `job_money (job_id, planned, received, due_now, credit, refunded, bank_planned,
  bank_received)`, readable by whoever sees the job's money.
- **Payment milestones.** `cash_before_dispatch`, `loan_balance` and `cash_last_15` are done by the
  database as soon as their dues are clear (`done_by_ledger` for a person); the `dispatch` step waits for
  the dues before dispatch (`payment_due`). The token at Won becomes a `booking` receipt.

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `receipt_record(p_job uuid, p_amount numeric, p_mode text, p_kind text, p_payer text = 'customer', p_details jsonb = '{}', p_step uuid = null)` | collections | as `payment_collect` | Any amount received, with what it is for. `p_details` as `payment_collect` (cash `receipt_path`, cheque or draft `cheque_no` `cheque_bank` `cheque_date` `cheque_photo_path`, UPI or bank `reference`, `payer_name`, `note`, `lat`, `lng`). `payment_collect` stays for Build 13 phones and calls it |
| `receipt_reverse(p_collection uuid, p_reason text)` | collections | `money.all` | No edits, only reversals: a reversing row (negative amount, `reverses`), the original marked (`already_reversed`, `reason_required`) |
| `payment_variation_add(p_job uuid, p_amount numeric, p_reason text, p_due_stage text)` | payment_steps | `money.all` | Extra work the customer agreed to, as a due |
| `receipt_refund(p_job uuid, p_amount numeric, p_mode text, p_reference text, p_reason text)` | collections | `money.refund` | Pays back credit (`refund_over_credit`) |

When the bank sanctions less than planned (`loan_save` with a lower `sanction_amount`), the gap moves from
the bank dues to the customer's margin money due, with a `payment` line. The subsidy is never a receipt.

**Referral ask.** A new Arka step `referral_ask` in `solar_on` ("Ask for referrals", ask, sales
executive, optional, 7 days). View `customer_referrals (customer_id, leads, won)` from leads whose
`referrer_customer_id` is the customer.

### 4.4 People and places (db-jobs, migration `20261103120000_people_and_places.sql`)

- **Archive or delete a person (note 4).** `staff.archived_at`, `staff.archived_by`.

| Function | Returns | Who | What |
| --- | --- | --- | --- |
| `staff_archive(p_staff uuid, p_name_typed text, p_to uuid = null)` | staff | `people.manage` | The person's name typed to confirm (`name_mismatch`); not yourself (`keep_your_own`) or the last owner (`owner_needed`). Their open leads and tasks go to `p_to` (`handover_required` when they have any and `p_to` is null). Inactive, out of every picker, name kept on the history |
| `staff_restore(p_staff uuid)` | staff | `people.manage` | Back to active |
| `staff_delete(p_staff uuid, p_name_typed text)` | void | `people.manage` | Only for someone with no work at all, no row anywhere naming them (`has_history`: archive instead) |

- **Office pin (note 7).** `office_set(p_lat float8, p_lng float8, p_radius_m int, p_name text)` returns
  jsonb, `settings.edit` (`radius_invalid` outside 50 to 1000 m, `name_required`), writes
  `settings.attendance.office` (`lat`, `lng`, `radius_m`, `name`). `attendance_check_in` and
  `attendance_check_out`: at the office the place reads the office name ("Office, Sanjay Place"); away,
  when the app sends an area name in `p_place`, it reads "Away, Sikandra, 2.4 km from the office".
- **Settings.** `settings_update(p_key text, p_patch jsonb)` returns jsonb, `settings.edit`: keys `crm`,
  `operations`, `attendance`, `company`; merges the top-level keys of `p_patch`; checks the known ones
  (section 4.2's `crm` keys, ints in range, ascending day lists, templates up to 1000 characters):
  `invalid_value` with the key as detail, `unknown_setting`.
- **Company** (for receipts): `settings.company` `{"name": "ST Green Energy", "address": "", "phone": "",
  "email": "", "gstin": ""}` when missing. Never invent values.

### 4.5 Who changes which shared database object

Both database parts run side by side, and a later migration's `create or replace` wins, so each shared
object has one owner. db-leads alone: `rights`, `role_save`, `staff_rights`, `private.can`,
`private.lead_access`, `can_see_lead`, `can_see_task`, `can_see_job`, `my_day`, `lead_list`, `task_done`,
the task kinds, and the lists of timeline, notification and call result kinds. db-jobs alone:
`lead_mark_won`, `job_step_*`, `job_next_stage`, `recipe_step_*`, `payment_*`, `receipt_*`, `cheque_move`,
`collection_verify`, `loan_save`, `job_list`, `attendance_*`, `staff_archive`, `staff_restore`,
`staff_delete`, `office_set`, `settings_update`. A part that needs a change in the other's object (a new
notification kind, say) uses what exists and writes it in its final report.

### 4.6 New error codes

`reminded_recently`, `call_not_yours`, `call_logged`, `lead_not_closed`, `backup_self`, `proof_missing`,
`undo_expired`, `undo_blocked`, `already_on_job`, `locked_field`, `done_by_ledger`, `payment_due`,
`already_reversed`, `refund_over_credit`, `name_mismatch`, `has_history`, `handover_required`,
`owner_keeps_rights`, `radius_invalid`, `unknown_setting`. Existing codes keep their meaning.

## 5. App parts

### 5.1 leads-page: the lead page (boards LeadPage, LeadDetails, CallDone, LogSheet, NextAction, LeadWin)

- **Header:** name, phone, area, Payment (Own funds, Bank loan, Not decided) under the name, the owner
  ("with Aryan"), stage and status tags, lead score; Call, WhatsApp, Log, Visit buttons. For a won lead,
  the job line from `lead_jobs` ("Won · Job 1043 · Installation", tappable only with `can_open`).
- **Next action card** first: type icon, what and when ("Fri 6 Nov, 11:00 am · Call"), why ("Follow-up 2
  of 4 after the quote"), tries today, whose; Change opens the Next action sheet (type, when, who, why;
  a reason is required when it differs from the proposal) and saves with `task_move` or `lead_log`.
- **Stage card:** the stepper and the win checklist ("To win: 4 of 5 done"), as on the board.
- **Tabs:** Activity, Quotes, Visits, Details.
  - Activity: where it stands on top, then key events by day. Key events: connected calls with their
    outcome, visits, quotes, stage and owner changes, money, notes, help, missed calls from the
    customer (never folded), enquiries. Unanswered tries, calls under the talk line and repeat tries fold
    into one line a day with the count and times. `details`, `reminder`, `next_action` and automatic lines
    sit under Changes; Show everything lists all. Filter chips as on the board.
  - Quotes: requirement lines, quote tasks, quotes with `valid_until` ("Valid until 15 Nov", amber in the
    last 3 days, red after) and Re-quote.
  - Visits: Tentative and Confirmed words; Book, Move, Confirm as today.
  - Details: cards by topic (Contact and address with Open in Maps; Connection from the bill with the
    bill photo, Ask for the bill on WhatsApp, and eligibility: Eligible, Eligible after corrections (load
    enhancement 3 to 4 kW, name correction) or Not eligible; Payment; Decision (who decides, by when,
    worries); Site; Need with the size suggestion from units (monthly units ÷ 120 is about the kW)). Each
    card has Edit, a sheet for that card only, saved with `lead_update`; missing answers in amber.
- **The outcome sheet (CallDone):** opened after a call (`CallTracker.takeFor` while mounted, or
  `callId` on open), or by Log with type Call (not verified). One tap for the disposition; when Connected:
  picks as tags, own words, and the missing qualification answers inline; the next action proposed by
  `lead_next_proposal` with one tap to accept, Change opens the Next action sheet; Do now buttons
  (WhatsApp: bill, documents list, brochure); Save calls `lead_log` (with `p_call` when known). Cannot
  close without a disposition and a next action, or Won, Lost, Disqualified or Nurture.
- **The Log sheet (LogSheet):** the type first (Call, WhatsApp call, WhatsApp chat, Site visit, Office
  visit, Note), then only that type's fields; saves with `lead_log`.
- **Watch mode:** with access `watch` the page is read only, with Remind (`lead_remind`), Help when asked
  (the help request on My Day), and Give to someone else (`lead_assign`, with `leads.assign`).
- **Windows (LeadWin):** the same parts in two columns: next action, stage and details on the left,
  activity on the right.
- Live: the page provider watches `leads`, `tasks`, `timeline`, `survey_bookings`, `site_checks`,
  `quotes`, `help_requests`, `call_records` for its lead.
- WhatsApp from the page fills the templates from `settings.crm.whatsapp` and logs a `whatsapp` line
  with what was sent. Booking a visit offers "Send the documents list on WhatsApp" (Documents early).
- Won: "Booking amount" words; the receipt photo is taken and uploaded (`job-files` after the job exists
  is not possible, so `lead-files/<lead id>/booking-receipt-<millis>.jpg`, passed as `p_receipt_path`).

### 5.2 leads-queue: queues, Add a lead, Needs attention (boards LeadQueue, LeadQueueExec, AddLead)

- **Anjali (holds `leads.new`):** Leads opens as work queues: Due now (late and due within the hour),
  New, Follow-ups, Visits, Nurture, All with search, and Team (with `leads.watch`, read only rows with the
  owner). Each row: icon tile of the next action, name, area, stage, the next action with its time (red
  when late) and reason, lead score, payment.
- **Executives:** My leads, only their own and those they help on: Due now, Follow-ups, Visits, Quotes,
  All.
- **Windows:** the queues as a table (ArkaTable) with filters and bulk Give to (for `leads.assign`), a
  Pipeline view (a column per stage with counts; stages move by what happened, never by dragging), and
  Needs attention.
- **Needs attention** (`/leads/attention`, and a card on Home for `leads.all`): rows from
  `needs_attention`, grouped by kind, with owner and how late.
- **Add a lead (AddLead):** the number first; at the tenth digit `lead_find_by_phone` runs and a known
  number shows a card at the top ("Rakesh Agarwal, Contacted, with Aryan") with Open the lead (when
  `can_open`), Add this enquiry (`lead_add_enquiry`), or Reopen (`lead_reopen`) for Nurture, Lost or
  Disqualified; then name, area, source (Referral asks who referred), about 10 seconds. Someone without
  `leads.new` sees "Added. It goes to Anjali first, who gives it to an executive."
- Live on `leads`, `tasks`, `survey_bookings`, `quotes`.

### 5.3 calls-day: calls, My Day, Home, notifications (board CallNotice; MyDay boards)

- **Calls on Android:** the tracker reads the call log after a dial (permission asked once, with a short
  why), sends matched calls to `calls_sync`, and sets `pending`. On every app open and resume it scans the
  call log since the last scan (kept in `shared_preferences`), matching numbers on the phone against a
  cached `my_lead_phones` (refreshed on open and on lead changes); unmatched calls never leave the phone.
  A dual-SIM phone can watch the office SIM only (a setting on this phone).
- **Call ended outside Arka:** with `phone_state`, while Arka runs, a call with a lead's number that ends
  shows a notification "Ritu Agrawal, 4 min. What happened?" opening `/leads/<id>?call=<id>`. Unanswered
  and short calls ask nothing.
- **Caller card:** a ringing call from a lead's or customer's number shows a notification with `line`.
- **Calls to log:** one row on My Day ("2 calls to log") opening a list from `my_calls_to_log`; each opens
  the lead with its call.
- **Quiet notifications:** only four kinds ring: a new lead to call now (`new_lead`), a missed call from a
  customer (`missed_call`), a visit in 30 minutes (scheduled on the phone from the person's visit tasks),
  and a call waiting for its outcome. Everything else shows in My Day without a sound. Local
  notifications only (no push service); a database notification reaches the phone through the live feed
  while Arka runs, and waits in My Day otherwise.
- **Setup page** "Calls on this phone" (from More): call log, phone state and notification permissions,
  the office SIM, battery saving exemption, the last scan.
- **My Day:** live (fixes notes 11 and 14); each task tagged Lead with the name or Job with the job number
  (note 12); icon tiles by action; "Covering for Aryan today" group for covered tasks; Calls to log row.
  Watchers (`tasks.watch`) can open a sales person's day; a job task they cannot open shows as one line.
- **Home:** live; Needs attention card for `leads.all`; calls to log.
- Windows: no calls, no call log; everything else the same.

### 5.4 jobs-money: steps and receipts

- **Step Done (note 17):** Done opens a confirm sheet showing the step's proof fields (photos with the
  count, number with unit, text, date, choice, yes or no) and extra photos; the database refuses until
  required proof is in, and the sheet names what is missing. After Done, an Undo bar for 10 seconds
  (`job_step_undo`). Reopen with a reason (`job_step_reopen`) for the person who did it, or with
  `jobs.reopen`. Every step shows its history from the `step` lines: done by whom and when, its photos and
  numbers, each reopen with its reason.
- **Conditional steps (note 15):** Name correction and Load enhancement show on the job when added; "Add a
  step" offers them by hand (`job_step_add`). Estimate paid (note 16) asks for its proof.
- **Money page:** a receipts ledger: the payment schedule (dues with what is paid), the receipts (type,
  payer, mode, reference, photo, received by, allocation), credit and refunds; Record a receipt
  (`receipt_record`, type first); Reverse with a reason; Add a variation; Refund credit. Payment steps are
  milestones that clear themselves. Each receipt has a PDF (package `pdf`, company details from
  `settings.company`, amount in words) shared with `share_plus`.
- Renames from the glossary across the module. The referral step opens WhatsApp with `referral_ask`.
- Photos go to `job-files` with `core/data/photos.dart`.

### 5.5 settings-people: Settings, People, Attendance

- **People:** on a person's page two switches, Watch the sales team's leads and Watch the sales team's
  tasks (`staff_set_right`, `people.manage`); a Backup for leave cover (`staff_set_backup`); Archive with
  the name typed and a handover picker (`staff_archive`), Restore, and Delete only without history
  (`staff_delete`).
- **Roles:** locked rights on the Owner role show a lock and cannot be unticked (note 3); only `role`
  rights are listed.
- **Steps of each stage:** the kind on the edit sheet for the team's own steps (note 5); a Proof section
  per step to add, order and edit fields, with locked fields shown locked (note 18).
- **Sales settings:** cadences, limits, SLA, quote validity, the talk line and redial minutes, WhatsApp
  templates (with a preview), the default telecaller; saved with `settings_update`.
- **Office pin (note 7):** "Set to where I am now", radius and name (`office_set`); Company details for
  receipts.
- **Check-in:** the place reads the office name inside the radius; away, the phone looks up the area name
  (package `geocoding`, Android) and sends it as `p_place`.

## 6. Boards

| Board | Screen |
| --- | --- |
| LeadPage | Lead page on the phone: header, quick actions, next action, stage, Activity |
| LeadDetails | Details tab: cards by topic, missing answers in amber |
| CallDone | The outcome sheet after a call |
| LogSheet | Log: the type first |
| NextAction | Next action: type, when, who, why |
| CallNotice | A call from the dialpad ended: the notification |
| LeadQueue | Leads for Anjali: the queues |
| LeadQueueExec | My leads for an executive |
| AddLead | Add a lead with the duplicate card |
| LeadWin | Lead page on Windows |

### 6.6 Icon tiles (one per kind, everywhere)

Call that connected: phone, green. Call that did not connect: phone with a missed arrow, grey. WhatsApp
call or chat: chat bubble, green (teal on the boards). Site visit or survey: house, blue. Office visit:
door, blue. Quote: quote sheet, indigo. Money received: ₹, gold. Note: sticky note, mint. Owner change:
person with a plus, amber. Help asked: headset, blue. Stage change or Won: flag or trophy, gold. New lead:
spark, yellow.

## 7. Merge and release

1. db-leads, then db-jobs, into `build14`; `node supabase/tests/run.mjs` passes on the merge.
2. The app parts into `build14`; a script checks every `rpc(...)` name and parameter in the app against
   the function signatures in the migrations.
3. CI on `check/build14` with `[native]` in the message (Android and Windows release builds).
4. One merge to `main`: `db.yml` applies the migrations to the test database, `app.yml` publishes
   "Latest test build". Then the testing checklist goes to Bharat.
