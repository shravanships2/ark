# Arka database: Sales CRM and Operations

The contract for the Leads, Jobs and My Day screens. It covers migration
`supabase/migrations/20261102090000_crm_and_jobs.sql`; staff, roles, customers, attendance and
notifications come from the foundation migration, and the roles editor from
`20261102110000_roles_editor.sql`. The tests in `supabase/tests/run.mjs` show every
function in use.

Build 14 adds, for leads, `20261103090000_lead_access.sql` (lead access levels full, watch and site; rights
of one person; every new lead lands with the telecaller; the owner keeps his rights; the live feed),
`20261103100000_calls_and_follow_ups.sql` (lead_log, the follow-up cadences, calls from the phone's call
log, repeat enquiries, Needs attention, leave cover, the quote's valid-until day, the new My Day and Leads
list columns) and `20261103130000_build14_fixups.sql` (lead_mark_won with the new rights); for jobs and
money, `20261103110000_steps_and_money.sql` (step proof, Undo and Reopen, the DISCOM correction steps, the
receipts ledger, the referral step) and, for people and places, `20261103120000_people_and_places.sql`
(archive or delete a person, the office pin, checked Settings).

Words: the app uses the Build 14 glossary. `later` is **Nurture**, `not_a_fit` is **Disqualified**, the call
result `talked` is **Connected**, a lead's next open task is its **Next action**, a `pencilled` visit is
**Tentative**, and `dots` is the **Lead score**. Timeline lines written since Build 14 use these words.

## How to use it

- **Read** tables and the two views with `supabase.from('<name>').select()`. Row security returns only the
  rows the signed-in person may see, so the app never filters for safety, only for the screen.
- **Change** nothing directly: inserts, updates and deletes are refused (`permission denied`). Every change
  is a function: `supabase.rpc('<name>', params: {'p_lead': id, ...})`. Each returns the row it made or
  changed, as one JSON object (my_day returns a list). Parameters with a default can be left out.
- **Errors** come back as an exception whose message is a short code (`PostgrestException.message`), like
  the attendance codes: map them to plain words in the repository. `duplicate_phone` also carries the
  open lead's id in `details`. The codes are listed at the end.
- **Times** are `timestamptz` (UTC on the wire); show them in Asia/Kolkata. Dates are office dates.
  Money is rupees (`numeric`). Paths are text pointers to files (Drive later).
- **Values** are lower-case keys made from the draft's words (`survey_booked` is "Survey booked",
  `couldnt_meet` is "Couldn't meet"). Every stage's words and order are in `stage_names`. The exact values
  of every other column are in its notes below.
- **jsonb parameters** (`p_details`, `p_answers`, `p_data`) take the table's column names as keys; keys
  that are not editable are ignored, and a JSON `null` clears a field.
- **Phones** can be typed any way (`+91 98370 10001`); they are stored as 10 digits.

## Things to know that the columns do not say

1. **The outcome sheet and the Log sheet** both call `lead_log` (Build 14): what happened (`p_kind`: a
   call, a WhatsApp call or chat, a site or office visit, a note), its result, and the next action in
   `p_next`: a call, a WhatsApp, an office meeting or the quote, at a time (the cadence's proposal from
   `lead_next_proposal`, or the person's own with a reason), or a close (Nurture, Lost, Disqualified). A
   visit is booked first with `survey_book`, then logged with `p_next` null. On an open lead it fails with
   `next_step_required` when no open task is left. Pass `p_task` (the task it answers) to close it with the
   outcome, and `p_call` (the call record) to log a call from the call log, verified. A call on a closed
   lead is kept as history only. Build 13 phones still call `lead_log_call` (`p_next_at` is a call at that
   time) and `lead_add_note`, which now go through `lead_log`.
2. **Whose next step.** A next action goes to the person writing it when they own or help on the lead, or
   when the lead has no owner and they are its telecaller or hold New leads; otherwise to the lead's owner
   (else its telecaller). Giving it to someone else needs Give leads (`p_next.owner`).
3. **The lead's next step** (`next_step`, `next_step_at`, `next_step_owner`) is the earliest open task on
   the lead, kept by the database. The Leads list sorts by `next_step_at`. A lead with nothing there has no
   next date.
4. **Stage and status.** `stage` is how far the lead got and never goes back; `status` says whether it is
   open. A Nurture (`later`) lead comes back to `open` when a call is logged on or after `revive_on`, or
   when someone books a visit, sends a quote or wins it; a Lost, Disqualified or Nurture lead is opened
   again by hand with `lead_reopen`.
5. **Dots** are worked out by the database after every action and again each night (the date lines);
   show `dots`, `dots_word`, and the lines in `dots_why`. Grey (`dots_why.grey`) means Not a fit.
6. **Tasks close through their own action**, which `task_done` refuses with `use_its_action`: calls,
   WhatsApps, office meetings and numbers to find (`lead_log` with `p_task`; a WhatsApp chat or an office
   visit also closes your own `whatsapp` or `meeting` task due by today when something else carries the
   lead), `help_request` (`help_close`), `visit` and `call_before_visit` of a booking
   (`visit_log`, `survey_record`), `assign_visit` (`survey_move` with an executive), `site_check`
   (`site_check_record`), `job_step` (`job_step_done`), `collection` (`payment_collect`), `service`
   (`ticket_close`). `task_done` closes the rest with an outcome. A quote task closes by itself when every
   active requirement line has a sent quote made from its latest version, or by `task_done` ("Not needed").
7. **My Day** (`my_day`): sections `help` (open help requests, always first), `late`, `today` (an open
   `assign_visit` shows here from the moment the visit is booked), `tomorrow`, `done` (done today). Show
   rows in `sort_order`. `paused` is true on a call whose lead has an open help request from its owner:
   show "Anjali is trying". Filters use `filter_group`. Build 14 adds each row's `action`, its cadence step
   (`attempt`, `cadence`, `cadence_step`, `cadence_of`: "Follow-up 2 of 4"), `tries` (unanswered tries from
   the call log), `cover_for` (the person whose task you cover today; covered tasks are on the backup's day,
   not the owner's), `can_open` (false for a job task whose job you cannot open) and `source` (`lead` or
   `job`).
8. **Visits.** Booking makes the executive's `call_before_visit` (an hour before, Settings) and `visit`
   tasks, or `assign_visit` for the person who booked when no executive is set yet (due at `assign_by`).
   Moving a visit moves them. A visit beyond the comfortable number in the slot is `pencilled` with
   `over_cap`; only that executive confirms it (`survey_confirm`).
9. **Job steps.** A step can be done once the job reaches its stage (`step_not_now` before). Name
   correction and Load enhancement can be done from Booking on (their `start_stage`), and a step that was
   reopened or added in a stage already passed can be done there. Each step carries its proof
   (`job_steps.proof`, copied from the recipe): the fields Done needs (table below, and "Proof fields").
   The app sends them in `p_values` and the database refuses Done until every required one is in
   (`proof_missing`, with the field key as `details` and its label as `hint`: "Needs the receipt photo").
   Some steps are done by the database: `token` at Won, `scan_documents` when every required document is
   in, `verify_documents` when every required document is verified, and the payment milestones by the
   ledger (10). Optional steps do not hold a stage; `job_next_stage` marks the ones left as not needed. A
   stage with no steps on this job is skipped (Subsidy on commercial and Give It Up jobs).
   - **Undo.** Done sets `undo_until` (30 seconds) and writes down what it changed in `done_effects`. The
     same person's `job_step_undo` in that time puts the job back exactly (the step, its task, the job's
     own fields, the people it added, its timeline line); once anything else changed on the job it is
     refused (`undo_blocked`), and after the 30 seconds `undo_expired`. The app shows its Undo bar for 10.
   - **Reopen.** After that, `job_step_reopen` with a reason: the person who did it while the job is still
     in that stage and no other step of the stage was done after it, otherwise someone with `jobs.reopen`
     (Owner and Manager). The step is to do again, its task opens for its owner, and its values go into
     the history line. The job's own fields keep the last values until it is done again.
   - **History.** Every done, skip, reopen and add writes a `step` line on the job's timeline with `detail`
     `step_id`, `recipe_key`, `action` (`done`, `skipped`, `reopened`, `added`), `values` and `reason`
     (and `value`, as before). The step sheet reads its history from these lines (`ref_id` is the step).
   - **Build 13 phones** call Done without `p_values`: their `p_value` and `p_proof_path` fill the step's
     first text or number field and first photo field, and only the locked fields (today's needs) are
     checked, with today's codes. The Build 14 app always sends `p_values` (at least `{}`).
10. **Money** is a ledger of receipts. Won makes the payment schedule (`payment_steps`, the dues);
    `job_list.price` (its total) shows only to those who see money. Every amount received is one receipt
    in `collections`, with what it is for (`kind`) and who paid (`payer`).
    - **Allocation**, per payer side (the bank's receipts pay the bank's dues; the customer's and others'
      pay the customer's): refunds first take back the newest money; then each receipt, oldest first,
      clears the due it names (`step_id`, which a person may give) and then the oldest open dues in
      position order, due yet or not; what is left is credit. `amount_paid` is that allocation counting
      cash, UPI and bank transfers once collected and cheques and drafts once cleared; `amount_verified`
      counts only verified money and cleared cheques. Reversed receipts and reversing rows never count. A
      bounced cheque stops counting, its due is open again and the collector gets a `cheque_bounced` task.
      A due falls due when the job reaches its `due_stage`.
    - **No edits, only reversals:** a wrong receipt is reversed (`receipt_reverse`) and entered again;
      credit is paid back with `receipt_refund`; extra work the customer agrees to is a `variation` due.
    - **The milestones clear themselves:** the ledger marks `cash_before_dispatch`, `loan_balance` and
      `cash_last_15` done as soon as the customer's dues falling due at or before their stage are paid and
      verified (even before the job reaches that stage), and back to to do if those dues open again before
      the job has left that stage. Nobody ticks them (`done_by_ledger`). Dispatch waits until the
      customer's dues up to Payment are paid and verified (`payment_due`).
    - **The bank gap:** when `loan_save` records a sanction below the bank's planned dues, the two loan
      disbursements are worked out again from the sanction (`bank_first_percent` first) and the gap moves to
      the customer's margin money due, with a `payment` line. The subsidy is never a receipt.
    - `job_money` sums it up per job (Views).
11. **Won** (`lead_mark_won`) makes the customer (matched by phone, else from the lead), the job with
    `job_no` and `tracking_code`, people on the job, every step from the recipe with its proof, the Booking
    stage's tasks, the documents checklist (Missing), the payment schedule with the booking amount as a
    `booking` receipt, the loan track on loan jobs, and the DISCOM corrections the lead already shows, each
    with its task at once: Name correction when the bill is not in the applicant's name (`names_match`
    false on the lead or the survey), Load enhancement when the sanctioned load is below the planned kW (the
    booked quote's `system_kw`, else the requirement's, else `suggested_kw`) or the survey found the load
    short. Any other eligibility check the survey found false makes a `fix` task; the name and the load no
    longer do. The lead's calls and quote task stop; booked visits stay.
12. **Cancelling.** Anyone on the job flags it (`job_ask_cancel`): `jobs.state` becomes `cancel_asked`
    and the owner is told. The owner decides (`job_decide_cancel`). A cancelled job is never deleted and
    refuses every action (`job_not_active`).
13. **The timeline.** Sales lines carry `lead_id`; job lines carry `job_id` (the Won line is on the lead).
    The job page's Activity reads `timeline` by `job_id`; add `lead_id = jobs.lead_id` for the whole story.
14. **Pushes** are rows in `notifications` (`to_staff`, `kind`, `title`, `body`, `ref_table`, `ref_id`) with
    these kinds: `task` (a task given to you), `lead_moved`, `help_answer`, `visit_moved`,
    `site_check_moved`, `site_check_result`, `task_helper`, `job_person`, `won` (play the won moment),
    `cancel_asked`, `cancel_decided`, and since Build 14 `new_lead` (a new or reopened lead for its
    telecaller; `ref_table` `leads`), `missed_call` (`leads`), `reminder` (`leads`), `enquiry` (a repeat
    enquiry, `leads`) and `covering` (you cover someone's calls today; `ref_table` `staff`, `ref_id` the
    person). Nobody gets a push for their own action (a missed call's push goes to the next action's owner
    even when it is the phone's owner).
15. **Customers** are made at Won. The foundation lets every staff member read `customers`; leads keep
    their own contact details under lead row security.
16. **Not built yet** (later sprints): IVR call matching (calls are matched from the phone's call log only),
    sending WhatsApp messages from the server (the app opens WhatsApp with the Settings text and logs it),
    escalations beyond Needs attention, AMC scheduling, Drive file access, the product lists for the
    requirement form, expenses, and help requests on jobs.
17. **Lead access** (Build 14): `full` (works the lead: every change needs it), `watch` (reads everything,
    reminds, helps when asked, gives the lead to someone else with Give leads) or `site` (the installer of a
    technical check: the lead and the check only). See "Who sees what".
18. **Every new lead lands with the telecaller** (note 21): `lead_create` honours `p_owner` only from
    `leads.assign` or `leads.all`; otherwise the lead has no owner and its telecaller is the person adding it
    when they hold New leads, else `settings.crm.default_telecaller` (an active New leads holder), else the
    New leads holder with the fewest open unassigned leads. The first call is the telecaller's (or the
    owner's), with a `new_lead` push in place of the task push. An executive sees a lead he added only once
    it is given to him (`lead_assign`). With nobody holding New leads the person adding it owns it.
19. **The cadences** (Settings, `crm.cadences`). `lead_next_proposal` says what comes next after an
    outcome; a task made from the proposal carries its `cadence`, `cadence_step` and `cadence_of`:
    - `speed_to_lead` (stage New): the first call within `first_call_minutes`, retries 1 and 3 hours after
      the lead came in (or was opened again), then on days 1, 3 and 7 at another time of day than the last
      try (6 steps); run out, it closes as Nurture for 30 days, and after 2 rounds as Lost (not reachable);
    - `qualification` (Contacted, no visit): days 2, 5 and 10 after the first contact; run out, Nurture;
    - `visit_confirmation` (Survey booked): the call before the visit (step 1), once more 10 minutes later
      (step 2), then the visit as booked;
    - Survey done: the quote task (the open one, from the office queue too);
    - `proposal` (Quote sent): days 1, 3, 7 and 15 after the quote, or the customer's own decision day when
      Connected and it falls while the quote holds; past the quote's `valid_until`, a re-quote;
    - `nurture` (Nurture): a WhatsApp check-in 2 days before `revive_on` (step 1), the call on it (step 2).
    Connected proposes the stage's next step (book the visit while New or Contacted); Call back asks the
    customer's time (`at` null); Wrong number proposes finding the right number (`find_number` task). Every
    time keeps to office hours and days off, at least 10 minutes ahead, an hour after the last attempt, at
    most 3 attempts a day (tries from the call log count), and no WhatsApp in the quiet hours (21:00 to
    08:00).
20. **Calls from the phone's call log** (`calls_sync`, never recordings): only numbers of leads and
    customers the person sees leave the phone (`my_lead_phones`); any other number is answered `ignored` and
    never stored. A conversation at or over `min_talk_seconds` waits for its outcome (`to_log`, "Calls to
    log"); a redial within `redial_minutes` of the person's previous call with the number joins its
    conversation (`grouped`, the first call carries the outcome); unanswered and short calls are tries
    (`try`: from the dialpad one folded line each, `detail.try`, counted in the call task's `tries`; from
    Arka the app asks for the outcome, and the day's end folds the rest); a missed or rejected incoming call
    is `missed`: its own line, a `call_back` due now for the next action's owner (one at a time) and a
    `missed_call` push. At `settle_time` (8:30 pm) conversations still waiting become `unlogged` with a line
    "Spoke 4 min, no outcome given" (the contact counts: New becomes Contacted).
21. **Leave cover.** A person's `backup_id` covers their open calls and WhatsApps due today or late when
    they have not checked in an hour after the office opens (`apply_cover`, every 15 minutes on working
    days): `cover_id` and `cover_until` (the end of the day) on the tasks, one `covering` push for the backup.
    The backup works those leads today (full access) and the next actions stay the owner's. Checking in ends
    the cover; it never carries to the next day; archiving a person clears the covers they hold and the
    `backup_id` naming them.
22. **Quotes hold `quote_valid_days`** (15): `valid_until` is the sent day plus 15. Sending one starts the
    proposal follow-ups for whoever works the lead (step 1 on day 1 at `follow_up_time`), in place of the
    other open follow-ups. Each morning (`quotes_expire`) a sent quote past `valid_until`, with no newer
    quote, ends its follow-ups and its lead's quote task asks "Re-quote: R-118 expired on 15 Nov".
23. **The same number again.** Add a lead first asks `lead_find_by_phone` (every lead with the number, even
    ones the person cannot open). A repeat enquiry joins its open or Nurture lead (`lead_add_enquiry`): the
    enquiry is kept, the next action's owner gets a call back within `first_call_minutes` (unless a call is
    due sooner) and an `enquiry` push. A closed lead is opened again (`lead_reopen`): no owner, back with
    the telecaller, a new first call (a new round of speed to lead).

## Who sees what (starting roles)

A person's access to a lead (`private.lead_access`, Build 14):

- **full** ("works the lead"): `leads.all`; or owns it; or helps on it (`lead_helpers`); or an open help
  request on it is addressed to them; or owns, helps on or covers today an open task on it (any kind but a
  technical check); or, while the lead has no owner, is its telecaller or holds `leads.new`.
- **watch**: holds `leads.watch` (a right of one person) and the lead's owner works leads (holds
  `leads.assigned` or `leads.new`), open or closed. Reads everything on the lead; changes nothing except
  `lead_remind`, `lead_assign` (with Give leads) and help asked of them.
- **site**: holds `site_checks.do` and a technical check on the lead is given to them: the lead's address
  and the check, no history, no quotes.
- otherwise none. Being the telecaller gives nothing once the lead has an owner.

Row security on leads, timeline, tasks, visits, surveys, quotes, requirement lines, help requests,
enquiries and call records reads it (`can_see_lead(p_lead, true)`: full or watch). Tasks are seen by their
owner, helpers and today's cover; on leads seen full or watch; on jobs seen; and with `tasks.watch` (a right
of one person) every task, of a lead or a job, whose owner works leads (seeing a job task does not open its
job). Every function that changes a lead, its tasks, visits, quotes, help requests or requirement lines
needs full access (the list at the end of "Functions").

| Role (rights) | Leads, their tasks, history and quotes | Jobs | Money and loans | ID and bank documents |
| --- | --- | --- | --- | --- |
| Owner (`leads.all`, `jobs.all`, `money.all`) | all | all | all | all |
| Manager (`leads.all`, `jobs.all`, `money.view`) | all | all | all, view | all |
| Telecaller (`leads.new`, `leads.assign`; Anjali also `leads.watch` and `tasks.watch`) | works the unassigned leads and those she helps on; watches the sales team's; their tasks | none (a won lead shows its job's line, `lead_jobs`) | none | none |
| Sales executive (`leads.assigned`, `money.collect`) | the leads he works | his jobs (sales executive, a step, a task) | his jobs | his jobs (to capture) |
| Document coordinator (`jobs.all`, `documents.view`) | none | all | all, view | all; she verifies |
| Inventory manager (no rights ticked) | none | jobs with his steps, tasks or tickets | none | none |
| Installation lead and installer (`site_checks.do`) | the lead of a technical check given to him, read only: no history, no quotes | jobs with his steps, tasks or tickets, or that he is added to | none | none |
| Bank coordinator (`jobs.loans`, `loans.files`) | none | loan jobs | loan jobs | Bank folder |

The recipe gives the inventory manager and the installation lead steps on every job, so today they see
every job. The job timeline's `payment` lines need money rights.

Job files sit in the private `job-files` bucket at `<job id>/steps/<step id>/<name>.jpg` (step proof) and
`<job id>/money/<name>.jpg` (receipt, cheque and draft photos): whoever sees the job reads the job's files
and uploads into its folder; the `money/` folder is read only by those who see the job's money. The
`job_money` view shows only to those who see the job's money; `customer_referrals` (two counts per
customer) to everyone in the team.

Lead files sit in the private `lead-files` bucket at `<lead id>/<name>.jpg` (the bill photo
`bill-<millis>.jpg`, the booking receipt `booking-receipt-<millis>.jpg`): whoever sees the lead (full or
watch) reads them, whoever works it (full) uploads.

The live feed (Supabase Realtime, publication `supabase_realtime`) carries every table the app watches:
`leads`, `tasks`, `timeline`, `survey_bookings`, `site_checks`, `quotes`, `help_requests`, `jobs`,
`job_steps`, `payment_steps`, `collections`, `documents`, `loans`, `call_records`, `notifications`,
`attendance_days`, `attendance_requests`, `staff`, `staff_roles`, `staff_rights`, `settings`, `enquiries`,
`roles`, `job_step_recipe`, `job_people`, `job_cancellations`, `service_tickets`. Row security still decides
which changes reach whom.

## Tables

### stage_names
The words and order of every stage. Read only: the keys and the order are part of the rules.

| column | type | notes |
| --- | --- | --- |
| pipeline | text not null | `lead`, `lead_status`, `job`, `loan` |
| key | text not null | the value stored in the other tables |
| label | text not null | the words to show |
| position | integer not null | the order |

### job_step_recipe
The steps inside each job stage (Module 2), copied onto each job at Won. Settings (`settings.edit`)
changes them through the recipe functions only (People and roles, below): who does a step, its days,
whether it is optional and its words; the team's own steps are added and taken out there. A change reaches
the running jobs (open steps and their tasks).

| column | type | notes |
| --- | --- | --- |
| key | text not null |  |
| pipeline | text not null |  |
| stage | text not null |  |
| position | integer not null |  |
| kind | text not null | `do`, `check`, `ask` |
| title | text not null |  |
| role_key | text not null | role that does it by default; `sales_exec` means the job's own sales executive |
| staff_id | uuid | or one named person |
| applies_to | text not null | `all`, `own_funds`, `bank_loan`, `dvvnl`, `no_survey`; `off` for a step taken out (past jobs keep it, new jobs do not get it; `discom_fixes` is off since Build 14) |
| optional | boolean not null | the stage moves on without it |
| due_days | integer not null | Do: days to do it; Check: the normal window; Ask: days until its task is due (0: at once) |
| skip_for | text[] not null | `give_it_up`, `commercial` skip it |
| custom | boolean not null | one of the team's own steps (added in Settings); Arka's own steps are false and cannot be taken out |
| proof | jsonb not null | the proof fields Done needs ("Proof fields" below); `[]` for none |
| condition | text | `name_mismatch`, `load_short`: added to a job at Won only when it holds, or by hand (`job_step_add`) |
| start_stage | text | the stage from which it can be done, before its own (`booking` for the DISCOM corrections) |

### leads
One row per enquiry. The Leads list reads `lead_list` (below).

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| customer_id | uuid | set for a returning customer, and at Won |
| name | text not null |  |
| phones | text[] not null | 10-digit mobile numbers, the first is the main one |
| second_contact_name | text |  |
| second_contact_phone | text |  |
| address | text |  |
| area | text |  |
| lat | float8 |  |
| lng | float8 |  |
| source | text not null | `website` `ivr` `whatsapp` `call` `walk_in` `camp` `referral` `meta_form` `indiamart` `justdial` `list` `old_crm` `other` |
| campaign | text |  |
| ad | text |  |
| utm | jsonb not null | every tag on the ad link |
| referrer_customer_id | uuid |  |
| referrer_name | text |  |
| form_answers | jsonb not null | website form fields as sent |
| own_house | boolean | false: rented, Not a fit for now |
| name_on_bill | text |  |
| names_match | boolean | same name on Aadhaar, bill and bank |
| monthly_bill | numeric(10,2) |  |
| monthly_units | integer |  |
| discom | text | `Torrent Power`, `DVVNL` |
| consumer_no | text |  |
| connection_type | text |  |
| sanctioned_kw | numeric(6,2) |  |
| phase | text | `single`, `three` |
| roof_type | text | `rcc`, `tin_shed`, `tiled` |
| shadow_free_sqft | integer |  |
| floors | integer |  |
| pay_way | text not null | `not_asked`, `own_funds`, `bank_loan`, `not_decided` |
| bill_photo_path | text | the electricity bill photo in `lead-files` (`lead_set_bill`) |
| worry | text | the customer's main worry, in words (lead_log `p_details.answers.worry`, `lead_update`) |
| loan_bank | text |  |
| customer_age | integer |  |
| aadhaar_mobile_linked | boolean |  |
| running_emis | boolean |  |
| loan_precheck_done | boolean not null | set when the loan pre-check is done |
| decider | text | who decides |
| decides_by | date |  |
| wanted_by | date |  |
| wants | text | what they want, if they know |
| fit | text | `fit`, `fit_with_fixes`, `not_a_fit` |
| suggested_kw | numeric(6,2) | from the units (4.2 a day per kW) and the roof (100 sq ft per kW) |
| owner_id | uuid | the one person working it now; null while it waits with the telecaller (note 21) |
| telecaller_id | uuid | the New leads holder it landed with |
| stage | text not null | how far it got: `new` `contacted` `survey_booked` `survey_done` `quote_sent` `won`; never goes back |
| status | text not null | `open`, `later` (Nurture), `lost`, `not_a_fit` (Disqualified), `won` |
| temperature | text | `hot`, `warm`, `cold` |
| dots | smallint not null | 0 to 5 |
| dots_why | jsonb not null | `{"adds": [text], "takes": [text], "grey": bool}`: the lines in words; grey means Not a fit |
| dots_word | text, generated | Very strong, Strong, Good, Unsure, Weak, Cold |
| next_step | text | title of the earliest open task (kept by the database) |
| next_step_at | timestamptz | its due time; the Leads list sorts by this |
| next_step_owner | uuid | whose task it is |
| close_reason | text | Lost or Not a fit: the reason; Later: why |
| competitor | text |  |
| competitor_price | numeric(12,2) |  |
| revive_on | date | Later: the call-back date |
| won_at | timestamptz |  |
| created_at | timestamptz not null |  |
| created_by | uuid |  |
| updated_at | timestamptz not null |  |

### lead_helpers
People helping on a lead (Ask Anjali to help, task helpers): they see and work the lead.

| column | type | notes |
| --- | --- | --- |
| lead_id | uuid not null |  |
| staff_id | uuid not null |  |
| added_by | uuid |  |
| added_at | timestamptz not null |  |

### timeline
One line for everything that happened on a lead or a job, with who and when. Newest first: `order at desc, id desc`.

| column | type | notes |
| --- | --- | --- |
| id | bigint not null |  |
| at | timestamptz not null |  |
| by_staff | uuid |  |
| lead_id | uuid |  |
| job_id | uuid |  |
| kind | text not null | `created` `details` `call` `visit` `note` `stage` `status` `assigned` `help` `survey` `site_check` `requirement` `quote` `task` `won` `step` `person` `document` `payment` `loan` `cancel` `ticket`; since Build 14 `whatsapp` (a chat), `office_visit`, `enquiry` (a repeat enquiry), `reminder`, `next_action` (a moved next action: `detail` `task_id`, `from`, `to`, `reason`, `owner_from`, `owner_to`) |
| summary | text not null | one line in plain words, with names ("Call by Aryan: Connected", "Missed call from Ritu Agrawal", "Spoke 6 min, no outcome given") |
| note | text | the person's own words |
| result | text | calls: `talked` `no_answer` `busy` `switched_off` `call_back` `wrong_number`, and `missed` (the customer called and nobody answered); a try under the talk line has none; visits: `met` `couldnt_meet`; checks: their result |
| tags | text[] not null | picks; these count in the dots: `not_answering` `price` `comparing` `replied_whatsapp` `asked_quote_or_visit`; `worry_answered` marks the worry answered |
| next_step_at | timestamptz |  |
| verified | boolean | calls: true for a call from the phone's call log (`p_call`, tries, missed and unlogged calls), false when typed by hand; WhatsApp calls are never verified |
| ref_table | text |  |
| ref_id | uuid |  |
| detail | jsonb not null | extra facts (from and to, changes). lead_log lines: `kind` (the `p_kind`), `met`, `met_by`, `at`, `from` (`customer` for a chat from the customer), `received`, `sent`, `answers`; from the call log `call_id`, `seconds` (the conversation's talk time), `calls`, `direction`, `source` (`arka`, `dialpad`), and `try`, `missed` or `unlogged` true; details lines `fields` and `answers` |

### survey_bookings
The survey booking board: days across, executives down, three slots a day.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| day | date not null |  |
| slot | text not null | `morning`, `afternoon`, `evening` |
| exact_time | time | when the customer gave one |
| visit_at | timestamptz not null | the exact time, or the start of the slot |
| executive_id | uuid | null: executive not picked yet |
| status | text not null | `pencilled` `confirmed` `met` `couldnt_meet` `done` `cancelled` |
| over_cap | boolean not null | more visits than the comfortable number in the slot: only the executive confirms it |
| assign_by | timestamptz not null | deadline to pick the executive |
| area | text |  |
| booked_by | uuid not null |  |
| booked_at | timestamptz not null |  |
| confirmed_by | uuid |  |
| confirmed_at | timestamptz |  |
| reached_at | timestamptz |  |
| reached_lat | float8 |  |
| reached_lng | float8 |  |
| outcome_note | text | Couldn't meet: the reason; cancelled: why |
| updated_at | timestamptz not null |  |

### surveys
The site survey and "How did it go?".

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| booking_id | uuid |  |
| done_by | uuid not null |  |
| done_at | timestamptz not null |  |
| plot_sqft | numeric(8,1) |  |
| roof_length_ft | numeric(6,1) |  |
| roof_width_ft | numeric(6,1) |  |
| shadow_free_sqft | numeric(8,1) |  |
| floors | integer |  |
| building_height_ft | numeric(6,1) |  |
| parapet_height_ft | numeric(4,1) |  |
| roof_objects | jsonb not null | `[{"object": text, "spot": text}]` |
| sketch_path | text |  |
| bill_photo_path | text |  |
| consumer_no | text |  |
| name_on_bill | text |  |
| sanctioned_kw | numeric(6,2) |  |
| phase | text |  |
| category | text |  |
| inverter_spot | text |  |
| cable_route_m | numeric(6,1) |  |
| earthing_spot | text |  |
| meter_distance_m | numeric(6,1) |  |
| main_board | text |  |
| stairs | text |  |
| lifting_path | text |  |
| eligibility | jsonb not null | object of booleans: `names_match` `own_name` `no_dues` `load_ok` `phase_ok` `domestic` `no_earlier_subsidy` `aadhaar_seeded` `loan_ready`; false makes a fix task at Won |
| photos | jsonb not null | object: `house_front` `roof_corners` `shade_objects` `meter_bill` `board_inverter` `earthing_cable`, each an array of paths |
| recommended_kw | numeric(6,2) |  |
| panel_count | integer |  |
| structure | text |  |
| result | text not null | `feasible`, `feasible_with_fixes`, `not_feasible` |
| keen | text | `hot`, `warm`, `cold` |
| said | text[] not null | quick picks from "How did it go?" |
| notes | text |  |
| roof_design_wanted | boolean |  |

### site_checks
Technical site checks by the installation team.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| booking_id | uuid |  |
| asked_by | uuid not null |  |
| asked_at | timestamptz not null |  |
| installer_id | uuid not null |  |
| check_at | timestamptz not null |  |
| what | text[] not null | `roof_strength` `structure_height` `shadow_area` `cable_route` `earthing` `customer_request` `other` |
| note | text |  |
| photos | text[] not null | survey photo paths sent with the ask |
| status | text not null | `asked`, `done`, `cancelled` |
| result | text | `feasible`, `feasible_with_changes`, `not_feasible` (Couldn't check keeps it `asked` with a new `check_at`) |
| changes | text | what has to change, in his words |
| result_note | text |  |
| result_photos | text[] not null |  |
| reached_at | timestamptz |  |
| reached_lat | float8 |  |
| reached_lng | float8 |  |
| done_at | timestamptz |  |

### requirement_lines
The requirement form, one line per quote the customer wants.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| version | integer not null | goes up on every saved change |
| name | text not null |  |
| name_custom | boolean not null | false: the name is made from the fields |
| basis | text not null | `before_survey`, `measured` |
| made_by | uuid not null |  |
| made_how | text not null | `call`, `visit`, `whatsapp`, `office` |
| made_at | timestamptz not null |  |
| updated_by | uuid not null |  |
| updated_at | timestamptz not null |  |
| active | boolean not null |  |
| discom | text |  |
| roof_type | text |  |
| sanctioned_kw | numeric(6,2) |  |
| phase | text |  |
| monthly_units | integer |  |
| monthly_bill | numeric(10,2) |  |
| load_enhancement | boolean |  |
| load_enhancement_kw | numeric(6,2) |  |
| system_type | text | `on_grid`, `hybrid`, `off_grid` |
| system_kw | numeric(6,2) |  |
| subsidy | text | `central_and_state`, `central_only`, `none` |
| panel_brand | text |  |
| panel_watt | text | picked or typed |
| panel_cell | text | `mono_perc`, `topcon` |
| panel_module | text | `glass_glass_bifacial`, `glass_backsheet` |
| panel_dcr | boolean |  |
| panel_count | integer |  |
| panel_kwp | numeric(6,2), generated | count x watt / 1000 |
| panel_in_list | boolean | false or null: Not in our list |
| panel_note | text |  |
| inverter_brand | text |  |
| inverter_model | text |  |
| inverter_kw | numeric(6,2) |  |
| inverter_type | text | `on_grid_string`, `hybrid`, `micro` |
| inverter_in_list | boolean |  |
| inverter_note | text |  |
| structure_material | text | `hdg`, `gi`, `zam` |
| structure_mounting | text | `standard`, `elevated` |
| structure_height | text | `4x6`, `6x8`, `8x10`, `custom` |
| structure_legs | integer | custom: legs a frame has |
| structure_leg_heights_ft | numeric(4,1)[] | custom: the height of each leg |
| structure_note | text |  |
| battery_brand | text |  |
| battery_model | text |  |
| battery_type | text | `lfp`, `tubular`; battery fields stay null on `on_grid` |
| battery_kwh | numeric(6,2) |  |
| battery_in_list | boolean |  |
| battery_note | text |  |
| pay_way | text | `own_funds`, `bank_loan` |
| loan_bank | text |  |
| token_mode | text | `upi`, `cash` |
| roof_design_wanted | boolean |  |
| decides_by | date |  |
| notes | text |  |
| site_check_id | uuid | the technical check whose note shows beside the line |

### requirement_versions
Every saved version of a line, with what changed.

| column | type | notes |
| --- | --- | --- |
| id | bigint not null |  |
| line_id | uuid not null |  |
| lead_id | uuid not null |  |
| version | integer not null |  |
| data | jsonb not null | the line as saved |
| changes | jsonb not null | `{"field": [old, new]}` |
| made_by | uuid not null |  |
| made_at | timestamptz not null |  |
| made_how | text |  |

### quotes
Quote history: every quote, newest is the highest `version`. Not visible to the installation team.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| line_id | uuid |  |
| line_version | integer | the line version it was made from |
| version | integer not null | 1, 2, 3 on the lead; highest is newest |
| quote_no | text |  |
| status | text not null | `not_sent`, `sent`, `booked`, `lost` |
| is_estimate | boolean not null | made before any survey: Estimate, before survey |
| system_kw | numeric(6,2) |  |
| kit | text |  |
| price | numeric(12,2) |  |
| discount | numeric(12,2) not null |  |
| discount_by | uuid |  |
| net_cost | numeric(12,2) | after subsidy |
| sent_at | timestamptz |  |
| valid_until | date | the last day the price holds: the sent day plus `quote_valid_days` (Things to know 22) |
| sent_by | uuid |  |
| sent_how | text | `quote_maker`, `whatsapp`, `by_hand` |
| link_url | text |  |
| file_path | text |  |
| note | text |  |
| requirement_changed | boolean not null | the line changed after this quote: show Revise |
| made_by | uuid not null |  |
| made_at | timestamptz not null |  |

### tasks
Everything on My Day.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| kind | text not null | `first_call` `understand_call` `follow_up` `call_back` `call_before_visit` `visit` `assign_visit` `quote` `help_request` `site_check` `collection` `cheque_bounced` `job_step` `document` `fix` `cancel_paperwork` `stock_return` `refund` `service` `other`; since Build 14 `whatsapp` (a WhatsApp to send), `meeting` (an office meeting), `find_number` (find the right number) |
| filter_group | text, generated | `calls` (with `whatsapp` and `find_number`) `visits` (with `meeting`) `quotes` `money` `other`: the My Day filters |
| action | text | lead tasks: `call` `whatsapp` `site_visit` `office_meeting` `quote` `other` (from the kind); null on job tasks |
| cadence | text | `speed_to_lead` `qualification` `visit_confirmation` `proposal` `nurture` (Things to know 19) |
| cadence_step | integer | the step in the cadence ("2 of 4") |
| cadence_of | integer | the cadence's steps |
| tries | integer not null | unanswered tries counted from the call log |
| moved | integer not null | how many times it was moved (`task_move`) |
| cover_id | uuid | who covers it today (leave cover) |
| cover_until | timestamptz | the end of that day |
| call_id | uuid | the call record that closed it |
| title | text not null |  |
| reason | text | why it is due |
| lead_id | uuid |  |
| job_id | uuid |  |
| ref_table | text | what it is about: `survey_bookings` `site_checks` `job_steps` `payment_steps` `help_requests` `documents` `collections` `service_tickets` `job_cancellations` |
| ref_id | uuid |  |
| owner_id | uuid | null only for a quote task in the office queue |
| due_at | timestamptz not null |  |
| status | text not null | `open`, `done`, `cancelled` |
| outcome | text |  |
| done_by | uuid |  |
| done_at | timestamptz |  |
| created_by | uuid |  |
| created_at | timestamptz not null |  |

### task_helpers

| column | type | notes |
| --- | --- | --- |
| task_id | uuid not null |  |
| staff_id | uuid not null |  |
| added_by | uuid |  |
| added_at | timestamptz not null |  |

### help_requests

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid |  |
| job_id | uuid |  |
| from_staff | uuid not null |  |
| to_staff | uuid not null |  |
| message | text not null |  |
| asks | text[] not null | `try_office_number` `remind_take_call` `find_visit_time` `check_interest` `other` |
| status | text not null | `open`, `closed` |
| outcome | text | `back_to_owner` `taken` `reassigned` `later` `lost` `not_reachable` `done` |
| outcome_note | text |  |
| task_id | uuid |  |
| created_at | timestamptz not null |  |
| closed_by | uuid |  |
| closed_at | timestamptz |  |

### call_records
One entry of a person's phone call log with a lead's or a customer's number (Build 14): the number, the
time and the length, never what was said. Written only by `calls_sync`, `lead_log` and `calls_settle`.
Readable by its `staff_id`, by `leads.all`, and by whoever sees the lead (full or watch).

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| staff_id | uuid not null | whose phone |
| lead_id | uuid | the lead of the number, or the lead the call was dialled for; a won customer's call carries the won lead |
| job_id | uuid | for a won customer's number |
| task_id | uuid | the task it was dialled for |
| phone | text not null | 10 digits |
| direction | text not null | `outgoing` `incoming` `missed` `rejected` |
| started_at | timestamptz not null |  |
| seconds | integer not null | talk time |
| sim | text | the phone's SIM label or account id |
| source | text not null | `arka` (dialled from Arka) or `dialpad` (found in the call log) |
| device_id | text not null | the call log entry's id; unique with `staff_id` |
| status | text not null | `to_log` (waits for its outcome), `try` (unanswered or under the talk line), `missed`, `grouped` (a redial in the conversation of `conversation_id`, which carries the outcome), `logged`, `unlogged` (the day ended without an outcome) |
| conversation_id | uuid | the conversation's first call |
| timeline_id | bigint | the line that holds its outcome (the contract says uuid; timeline ids are bigint) |
| created_at | timestamptz not null |  |

### enquiries
Every enquiry that brought a lead: the first (made with the lead, and backfilled for the leads before
Build 14) and each repeat one (`lead_add_enquiry`, `lead_reopen` with a source). Readable by whoever sees
the lead (full or watch).

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| lead_id | uuid not null |  |
| source | text not null | as `leads.source` |
| campaign | text |  |
| ad | text |  |
| utm | jsonb not null |  |
| referrer_customer_id | uuid |  |
| referrer_name | text |  |
| form_answers | jsonb not null |  |
| note | text |  |
| created_by | uuid |  |
| created_at | timestamptz not null |  |

### staff_rights
Rights given to one person (Build 14), beside the rights of their roles: the `person` rights of `rights`
(`leads.watch`, `tasks.watch`). Readable by every active staff member; changed only by `staff_set_right`.
Every rule that asks whether someone holds a right counts both.

| column | type | notes |
| --- | --- | --- |
| staff_id | uuid not null |  |
| right_key | text not null |  |
| given_by | uuid |  |
| given_at | timestamptz not null |  |

`rights` gains `scope` (`role`: ticked on roles in the role editor; `person`: switched on one person in
People) and `owner_locked` (true for `leads.all`, `jobs.all`, `money.all`, `people.manage`,
`settings.edit`: the owner role keeps them). The Build 14 rights: `leads.new` (role, "New leads": every new
and unassigned lead comes to you first, and you give it to an executive) in place of `leads.sales_team`;
`leads.watch` (person, "Watch the sales team's leads": read only, with Remind, Help when asked and Give to
someone else) and `tasks.watch` (person, "Watch the sales team's tasks": their tasks, their day and their
end of day report) in place of `leads.sales_team` and `team.follow`. The Telecaller role holds `leads.new`;
Anjali holds both watch rights; both Shravans hold `tasks.watch`. `staff` gains `backup_id` (who covers
their calls when they are away).

### jobs

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| job_no | text not null | `STG_2026_045` |
| job_year | integer not null |  |
| job_seq | integer not null |  |
| lead_id | uuid not null |  |
| customer_id | uuid not null |  |
| quote_id | uuid |  |
| segment | text not null | `residential`, `commercial` |
| variant | text not null | `standard`, `give_it_up` |
| pay_way | text not null | `own_funds`, `bank_loan` |
| discom | text |  |
| system_kw | numeric(6,2) | applied capacity |
| system_type | text |  |
| installed_kw | numeric(6,2) |  |
| stage | text not null | `booking` `registration` `discom_approval` `payment` `installation` `net_meter` `solar_on` `subsidy` `service` |
| stage_since | timestamptz not null |  |
| state | text not null | `active`, `cancel_asked`, `cancelled` |
| portal_app_no | text |  |
| portal_registered_on | date | starts the portal age clock |
| discom_approved_on | date |  |
| dcr_cert_no | text |  |
| net_meter_no | text |  |
| solar_on_at | timestamptz |  |
| handover_at | timestamptz |  |
| central_subsidy_on | date |  |
| state_subsidy_on | date |  |
| second_contact_name | text |  |
| second_contact_phone | text |  |
| tracking_code | text not null | the customer's page link code (64 hex characters) |
| booked_by | uuid not null |  |
| booked_at | timestamptz not null |  |

### job_stage_history

| column | type | notes |
| --- | --- | --- |
| id | bigint not null |  |
| job_id | uuid not null |  |
| stage | text not null |  |
| entered_at | timestamptz not null |  |
| entered_by | uuid |  |
| left_at | timestamptz |  |
| note | text |  |

### job_people
Who did what on the job.

| column | type | notes |
| --- | --- | --- |
| job_id | uuid not null |  |
| staff_id | uuid not null |  |
| role | text not null | `telecaller` `sales_executive` `surveyor` `documents` `installation_lead` `installer` `checker` `approver` `discom` `bank` `closer` |
| added_by | uuid |  |
| added_at | timestamptz not null |  |

### job_steps
The steps of this job, Do, Check or Ask, each with one owner.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| job_id | uuid not null |  |
| recipe_key | text not null |  |
| stage | text not null |  |
| position | integer not null |  |
| kind | text not null | `do`, `check`, `ask` |
| title | text not null |  |
| optional | boolean not null |  |
| owner_id | uuid |  |
| status | text not null | `todo`, `done`, `skipped`; to do in a stage already passed when reopened or added late |
| next_check_on | date | Check steps: when someone looks again |
| waiting_on | text | Check steps (Build 15): who we wait on, in words ("SBI, Kamla Nagar (Mr. Bhardwaj, 9837030001)", "Torrent Power", "PM Surya Ghar portal"). A running bank wait follows the loan: a change of bank, branch or officer on `loans` rewrites it (trigger `loans_wait_words`); a branch typed with its bank ("SBI Khandari") does not repeat the bank |
| wait_since | timestamptz | Check steps: when the wait started (the step became current, or an issue holding it was resolved) |
| wait_days | integer | Check steps: the days the wait is expected to take (its recipe's days; past them it goes to Needs attention); the first check may come sooner (`next_check_on`). The first check falls on a working day (Settings, attendance: days off and holidays) |
| value | text | the first text or number field's value (application, DCR or meter number, installed kW), for Build 13 |
| proof_path | text | the first photo field's first path, for Build 13 |
| note | text |  |
| done_by | uuid | who did it (for a step the database did, the person whose action did it) |
| done_at | timestamptz |  |
| proof | jsonb not null | the step's proof fields, copied from the recipe (open copies follow Settings) |
| values | jsonb not null | what the proof holds, by field key ("Proof fields"); `{}` until done |
| undo_until | timestamptz | Done can be undone by the same person until then (30 seconds) |
| done_effects | jsonb | what the Done changed, for Undo: `mark`, `job` (the job's fields with their old values), `step` (its old fields), `tasks` (closed, with their old fields), `made_tasks`, `notifications`, `timeline` (ids), `job_people` (added), `steps` (done by the database because of it). Null when there is nothing to undo |

#### Proof fields
`proof` is a list of fields, each with every key (a checklist also has `items`, Build 15):
`{"key": "receipt_photo", "label": "Receipt photo", "type": "photo", "required": true, "min": 1, "unit": null, "options": null, "pattern": null, "locked": false}`.

- `type`: `photo` `number` `text` `date` `choice` `yesno` `checklist`. `min` is the photo count (photos only, 1 to 20);
  `unit` labels a number (`₹`, `kW`); `options` lists a choice; `pattern` checks a text (a regular
  expression); `locked` marks a field Arka's own rules read (it cannot be removed or loosened; only its
  label changes). Keys are lower case words (`[a-z][a-z0-9_]*`).
- `values` by type: photo a list of `{path, at, lat, lng}` (as `StoredPhoto.toJson()`; a plain path is read
  as a photo); number a JSON number (a numeric string is taken); text a string (trimmed, up to 500); date
  `"YYYY-MM-DD"`; choice one of `options`; yesno `true` or `false`; checklist the list of ticked item keys,
  kept in the list's order. Empty is missing: null, blank text, an
  empty list. `values.extra_photos` takes extra photos on any step. Other keys are dropped.
- A checklist (Build 15: the DVVNL file, the bank file, the upload from both logins) has `items`, 1 to 40
  `{"key", "label", "document_kind"}` (`document_kind`: a kind of the documents list, or null); required means
  every item ticked (`proof_missing` otherwise); a key not on its list is `invalid_value`. The app marks an
  item "in Arka" when the job has that kind of document.
- Errors (Build 14 app): `proof_missing` (detail: the key; hint: the label) for a required field that is
  missing or has fewer photos than `min`; `invalid_value` (detail: the key) for a value of the wrong kind or
  not matching its pattern, except the DCR number (`dcr_number_invalid`).

### documents
The documents checklist. Visible only to those who see ID and bank documents (table above).

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| job_id | uuid not null |  |
| kind | text not null | `aadhaar_front` `aadhaar_back` `pan` `bill` `passbook` `bank_stamp_page` `photo` `ownership_proof` `loan_papers` `income_proof` `co_borrower_kyc` `jan_samarth_etoken` `sanction_letter` `loan_agreement` `quotation` `feasibility_report` `agreement` `wcr` `satisfaction_letter` `dcr_certificate` `handover_sheet` |
| label | text not null |  |
| folder | text not null | `documents`, `bank` |
| required | boolean not null | the booking checklist; `bank_stamp_page` is not required |
| status | text not null | `missing`, `received`, `verified`, `rejected` |
| reject_reason | text |  |
| file_path | text | a pointer to the file; opening ID and bank files is checked where files are served (Drive, later) |
| received_by | uuid |  |
| received_at | timestamptz |  |
| verified_by | uuid |  |
| verified_at | timestamptz |  |

### payment_steps
The payment schedule (the dues): the booking amount, the cash plan or the loan split, and variations.
Visible only with money rights.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| job_id | uuid not null |  |
| position | integer not null |  |
| kind | text not null | `token` (Booking amount) `booking` (At booking) `before_dispatch` `after_installation` `balance` (Margin money before dispatch) `bank_first` (Loan disbursement 1) `bank_last` (Loan disbursement 2) `variation` (extra work, label `Variation: <reason>`) |
| label | text not null | the words to show |
| payer | text not null | `customer`, `bank` |
| amount_due | numeric(12,2) not null |  |
| due_stage | text | the job stage at which it falls due |
| is_due | boolean not null |  |
| collect_at | timestamptz | the agreed date and time |
| collector_id | uuid |  |
| promised_reason | text | set with a new date: a promise or a slip |
| on_hold | boolean not null | not set by any function yet (money on hold for a complaint comes later) |
| hold_reason | text |  |
| amount_paid | numeric(12,2) not null | the allocation of receipts to this due (Things to know 10): cash, UPI and bank once collected, cheques and drafts once cleared |
| amount_verified | numeric(12,2) not null | the same with verified money and cleared cheques only |
| status | text not null | `not_due` `due` `collection_set` `promised` `collected` (paid, not all verified) `cheque_clearing` (paid once a cheque or draft clears) `verified` `on_hold` |

### collections
The receipts ledger: every amount received, what it is for, and where each cheque or draft is. Nothing is
edited: a reversal and a refund are rows of their own.

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| receipt_no | integer not null | numbered by the database, for the receipt PDF |
| job_id | uuid not null |  |
| kind | text not null | `booking` (the booking amount) `advance` `margin` (margin money) `loan_disbursement` `milestone` `variation` `refund` |
| step_id | uuid | the due it was given for (it pays that due first); null: the oldest open dues |
| payer | text not null | `customer`, `bank` (loan disbursements only, by bank transfer), `other` (someone paying for the customer; the customer's side) |
| payer_name | text | who paid, when it was not the customer or to say who |
| amount | numeric(12,2) not null | above 0 for a receipt; below 0 for a refund and for a reversing row (the opposite of the original) |
| mode | text not null | `cash`, `cheque`, `demand_draft` (like a cheque), `upi`, `bank_transfer` |
| reference | text | UPI or bank reference, UTR for a bank payment; for a refund, its reference |
| receipt_path | text |  |
| cheque_no | text | a cheque's or a draft's number |
| cheque_bank | text |  |
| cheque_date | date |  |
| cheque_photo_path | text |  |
| state | text not null | cash, UPI, bank: `collected` then `verified`; cheque or draft: `with_executive` `at_office` `deposited` `cleared` or `bounced`; reversing rows and refunds: `verified` |
| reverses | uuid | on a reversing row: the receipt it reverses |
| reversed_by | uuid | on a reversed receipt: its reversing row (neither counts any more) |
| reverse_reason | text | why it was reversed |
| held_by | uuid | cheques: who has it now |
| state_at | timestamptz not null | since when |
| deposit_bank | text |  |
| deposit_on | date |  |
| deposit_slip_path | text |  |
| collected_by | uuid not null |  |
| collected_at | timestamptz not null |  |
| lat | float8 |  |
| lng | float8 |  |
| verified_by | uuid |  |
| verified_at | timestamptz |  |
| note | text |  |

### loans
The loan track on loan jobs (one row per job).

| column | type | notes |
| --- | --- | --- |
| job_id | uuid not null |  |
| step | text not null | `pre_check` `jan_samarth` `branch_visit` `sanction` `wcr_bank_visit` `bank_payments` `done` |
| bank | text |  |
| branch | text |  |
| officer_name | text |  |
| officer_phone | text |  |
| pre_check | jsonb not null | free object: CIBIL, running loans, age, co-borrower... |
| e_token | text |  |
| sanction_amount | numeric(12,2) |  |
| loan_account_no | text |  |
| sanctioned_on | date |  |
| bank_checked_on | date |  |
| wcr_sent_on | date |  |
| bank_visit_asked_on | date |  |
| next_check_on | date |  |
| updated_by | uuid |  |
| updated_at | timestamptz not null |  |

### job_cancellations

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| job_id | uuid not null |  |
| reason | text not null |  |
| note | text |  |
| stage_reached | text not null |  |
| asked_by | uuid not null |  |
| asked_at | timestamptz not null |  |
| status | text not null | `asked`, `cancelled`, `kept` |
| decided_by | uuid |  |
| decided_at | timestamptz |  |
| decision_note | text |  |
| paid_amount | numeric(12,2) | what the customer had paid when decided |
| refund_amount | numeric(12,2) |  |
| refund_how | text |  |
| refund_paid_on | date | null with a refund amount: still to pay |
| kept_amount | numeric(12,2) |  |

### service_tickets

| column | type | notes |
| --- | --- | --- |
| id | uuid not null |  |
| ticket_no | integer not null |  |
| job_id | uuid not null |  |
| kind | text not null | `complaint` `amc_visit` `portal_complaint` `inspection_defect` `first_bill_check` |
| category | text | `no_generation` `low_generation` `inverter_error` `bill_not_reduced` `panel_damage` `leakage` `loose_wire` `app_offline` `meter` `structure` `other` |
| source | text not null | `call` `whatsapp` `page` `portal` `inspection` `schedule` `staff` |
| description | text not null |  |
| owner_id | uuid not null |  |
| status | text not null | `open`, `closed` |
| reply_by | timestamptz | complaints: the end of the office day |
| due_at | timestamptz not null | the clock: 2 days to visit, 8 for a portal complaint, 15 for a defect (Settings) |
| opened_by | uuid not null |  |
| opened_at | timestamptz not null |  |
| closed_by | uuid |  |
| closed_at | timestamptz |  |
| resolution | text |  |
| customer_confirmed | boolean |  |
| rating | smallint | 1 to 5 |
| inverter_reading | text |  |
| photos | text[] not null |  |
| task_id | uuid |  |

## Views

- **`lead_list`**: every `leads` column plus `owner_name`, `telecaller_name`, `stage_label`, `help_open`
  (an open help request), and since Build 14 (for the leads the person works or watches; null otherwise):
  `next_task_id`, `next_action` (the `action` of the next task), `next_kind`, `next_reason`,
  `next_is_late`, `next_cadence`, `next_cadence_step`, `next_cadence_of`, `next_tries`, `enquiries` (count),
  `last_source` (of the newest enquiry), `last_activity_at` (the newest key event, tries left out),
  `visit_id`, `visit_at`, `visit_status` (the open visit, else the newest), `quote_no` and
  `quote_valid_until` (the newest sent quote), and `access` (`full`, `watch` or `site`).
- **`job_list`**: every `jobs` column plus `customer_name`, `customer_phones`, `customer_area`,
  `sales_executive_name`, `stage_label`, `steps_open` (required steps left in this stage),
  `next_step_title`, `portal_age_days` (days since registration, until Service; amber from 45, red from 60,
  `settings.operations`), `price` and `paid_by_customer` (null without money rights).
- **`job_money`**: one row per job the person sees the money of: `job_id`, `planned` (the customer's dues),
  `received` (what the customer's side paid that counts: collected cash, UPI and bank money, cleared
  cheques and drafts; not reversed), `due_now` (the customer's dues that are due and unpaid), `credit` (what
  is left above every due, both sides, after refunds), `refunded`, `bank_planned` (the bank's dues),
  `bank_received`. All numeric.
- **`customer_referrals`**: `customer_id`, `leads` (leads whose `referrer_customer_id` is the customer) and
  `won` (of those, won), for every staff member (counts only).

## Job steps: keys and what they need

Build 15 (12 and 13 Nov 2026): the steps as Bharat laid them out for Torrent, DVVNL and bank loan jobs.
A step starts when the steps in its recipe's `after_keys` are done, skipped or not on the job (its task comes
then, and Done before is `step_not_now` with the step it waits for as the detail); `start_stage` lets a step
of a later stage start earlier (the loan file runs alongside Registration and DISCOM approval). A step's
`place` puts its task on Outside work. The proof fields are keyed as below (`*` locked: Arka's own rules read
them; a Build 13 phone's `p_value` fills the first text or number field and `p_proof_path` the first photo
field). Settings may change the unlocked fields, the titles, owners and days, and add steps of their own
(`custom_...`, placed between Arka's, whose positions go in tens).

| Stage | `recipe_key` (kind, default owner, place; waits for) | Proof fields and rules |
| --- | --- | --- |
| booking | `site_survey` (do, sales exec, only when the booking amount came before any survey), `token` (done at Won), `scan_documents` (sales exec), `updates_number` (ask, sales exec), `verify_documents` (document coordinator) | as Build 14 |
| registration | `portal_register` (document coordinator, PM portal); `name_correction` and `load_enhancement` (inventory, DISCOM office, 21 days, only when needed; after `portal_register`); `agreement_made` (document coordinator; after the registration and both corrections: the new bill in hand); `agreement_stamped` (inventory, DISCOM office; after `agreement_made`); `agreement_sent` (PM portal; after the stamp); `feasibility_report` (PM portal; after `agreement_made`); `agreement_approved` (PM portal, the customer's one-time code; after `agreement_sent`) | `portal_register`: `application_no`* (text). The corrections: as Build 14 |
| discom_approval | `discom_feasibility` (check, document coordinator, PM portal, 15 days) | `discom_fixes` stays off |
| payment | own funds: `cash_before_dispatch` (ask, the ledger). Loan, from Registration on: `jansamarth_apply` (document coordinator, JanSamarth; after `feasibility_report`), `bank_file` (document coordinator; after `jansamarth_apply` and `discom_feasibility`), `bank_file_submitted` (sales exec, bank; after `bank_file`), `loan_sanctioned` (check, sales exec, bank, first check 7 days, 30 expected; after `bank_file_submitted`), then `loan_balance` (ask, optional, the ledger: the margin money) | `bank_file`: `documents` (checklist of 12: digital approval letter, quotation, Aadhaar, PAN, electricity bill, empanelment letter, e-token, acknowledgement letter, feasibility report, pre-photo, approval of feasibility, receipt of the customer's own share). `loan_sanctioned` is answered with `job_step_check` (Rejected opens the application, the bank file and its submission again) |
| installation | `dispatch` (inventory), `serials`, `install` (the job's installation lead), `install_check` (inventory), `install_approve` (manager), `wcr_signed` (loan jobs) | as Build 14 |
| net_meter | `dcr_number` (not on Give It Up); `portal_upload` (PM portal; after `dcr_number`). Torrent: `torrent_survey` (check, inventory, DISCOM office, 7 days; after the upload), `estimate_paid` (inventory, DISCOM office, 5 days; after the survey), `net_meter` (check, inventory, DISCOM office, 5 days; after the estimate). DVVNL: `dvvnl_file` (document coordinator; after the upload), `dvvnl_file_signed` (inventory, the customer's subdivision: its JE signs the file), `dvvnl_file_submitted` (inventory, the division office at Kamla Nagar); no survey, no estimate and no meter step: the submission ends the stage. Loan, from Installation on: `wcr_bank` (sales exec, bank; after `wcr_signed`) | `portal_upload`: `uploaded` (checklist: the vendor login and the consumer login). `dvvnl_file`: `subdivision`* (text, the customer's subdivision, asked of the customer; kept on the job as `jobs.discom_subdivision`), `documents` (checklist of 10: JCR, e-token, feasibility letter, agreement, Aadhaar, empanelment letter, DCR certificate, acknowledgement letter, post photo, electricity bill). Others as Build 14 |
| solar_on | `switch_on` (inventory); Torrent: `jcr_made` (document coordinator; after `switch_on`), `jcr_submitted` (inventory, DISCOM office; after `jcr_made`; on DVVNL the JCR goes in the DVVNL file); `cash_last_15` (ask, own funds, the ledger); `handover` (inventory; after `cash_last_15`); `referral_ask` (ask, optional) | `handover`: `signed_sheet`* (photo); waits for the customer's dues up to Solar ON (`payment_due`): the last 15% on own funds, the margin money on a loan, never the bank's money |
| subsidy | `subsidy_redeem` (check, document coordinator, PM portal, Torrent: from Solar ON, 7 days after `jcr_submitted`) or `subsidy_redeem_dvvnl` (DVVNL: 15 days after `dvvnl_file_submitted`); `central_subsidy` (check, PM portal, first check 15 days, 20 expected; after the redeem); `state_subsidy` (check, 75 days; after the central one) | not on commercial or Give It Up jobs |
| service | `closure` (inventory, 45 days) | Service is the last stage (`last_stage`) |

Places: `torrent_office` and `dvvnl_office` read as the job's own DISCOM office; on DVVNL jobs
`dvvnl_subdivision` reads as the customer's subdivision (`dvvnl_sub:<subdivision>`, "DVVNL Shahganj
subdivision"; "DVVNL subdivision (ask the customer)" while not known) and `dvvnl_division` as the division
office at Kamla Nagar, where every signed file is submitted; `bank` as the job's bank and branch
(`bank:<bank>|<branch>`); `pm_portal` and `jansamarth` are work done on a screen. Give to (`job_discom`) and
trips take the DVVNL places as DISCOM work.

## Functions

Call with `supabase.rpc(name, params: {...})`. Each takes the signed-in person and the server's clock.

### Leads

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `lead_create(p_name text, p_phone text, p_area text = null, p_source text = 'walk_in', p_details jsonb = '{}', p_owner uuid = null)` | leads | `leads.all`, `leads.assign`, `leads.assigned` or `leads.new`; `p_owner` is honoured only from `leads.assign` or `leads.all` (otherwise left out, not refused) | Quick add or any new enquiry (Things to know 18). `p_details` may hold any lead field plus `campaign`, `ad`, `utm`, `referrer_customer_id`, `referrer_name`, `form_answers`. Makes the first enquiry and the first call task (step 1 of speed to lead), due 5 minutes later in office time, with a `new_lead` push. `duplicate_phone` when the number has an open or Nurture lead |
| `lead_update(p_lead uuid, p_details jsonb)` | leads | works the lead | Corrects contact, connection and need fields (any status), the `worry` too |
| `lead_qualify(p_lead uuid, p_answers jsonb, p_fit text, p_reason text = null)` | leads | works the lead | The qualifying questions: answers, then `fit`, `fit_with_fixes` or `not_a_fit` (reason required; closes the lead). Sets `suggested_kw`; New becomes Contacted |
| `lead_assign(p_lead uuid, p_to uuid, p_first_task text = 'understand_call', p_note text = null)` | leads | `leads.assign`, with any access to the lead (a watcher gives the sales team's leads) | Gives the lead: first task `understand_call`, `quote` or `visit`, or null for none, due within the hour of office time. Cancels the waiting calls and WhatsApps; the old owner is told. `lead_closed` for a closed lead |
| `lead_log(p_lead uuid, p_kind text, p_result text = null, p_note text = null, p_tags text[] = '{}', p_details jsonb = '{}', p_next jsonb = null, p_task uuid = null, p_call uuid = null)` | timeline | works the lead | The one way to record what happened (Things to know 1), below |
| `lead_next_proposal(p_lead uuid, p_result text = null, p_task uuid = null)` | jsonb | works the lead | What the cadence proposes after this outcome (Things to know 19): `{"type", "at", "owner", "owner_name", "cadence", "step", "of", "label", "why"}` ("Follow-up 2 of 4 after the quote"; "No answer: next try in 1 hour, in office hours"), or `{"close": "nurture", "until", "why"}` and `{"close": "lost", "why"}` when a cadence runs out; `{}` when nothing applies. `lead_closed` on a closed lead, `invalid_value` for a result the outcome sheet does not have |
| `lead_log_call(p_lead uuid, p_result text, p_note text = null, p_tags text[] = '{}', p_next_at timestamptz = null, p_task uuid = null)` | timeline | works the lead | Build 13 phones: `lead_log` of a call, with a call at `p_next_at` as its next action |
| `lead_add_note(p_lead uuid, p_note text, p_tags text[] = '{}', p_next_at timestamptz = null)` | timeline | works the lead | Build 13 phones: `lead_log` of a note, the next step optional as before |
| `lead_remind(p_lead uuid, p_note text = null)` | timeline | full or watch | A `reminder` push to whoever has the next action and a `reminder` line. Once an hour per person and lead (`reminded_recently`); `lead_closed` for a closed lead |
| `lead_find_by_phone(p_phone text)` | list (below) | anyone who may add leads | Every lead with this number (the last 10 digits), newest first, even ones the person cannot open (`can_open`) |
| `lead_add_enquiry(p_lead uuid, p_source text, p_details jsonb = '{}', p_note text = null)` | enquiries | anyone who may add leads | A repeat enquiry joins its open or Nurture lead (`lead_closed` otherwise: open it again). `p_details`: `campaign`, `ad`, `utm`, `referrer_customer_id`, `referrer_name`, `form_answers`. The next action's owner gets a `call_back` due in `first_call_minutes` (unless an open call is due sooner), an `enquiry` push, and the lead an `enquiry` line |
| `lead_reopen(p_lead uuid, p_reason text, p_source text = null)` | leads | `leads.new`, `leads.assign` or `leads.all` | A Lost, Disqualified or Nurture lead opens again: no owner, its telecaller (you, when you hold New leads), its waiting follow-ups replaced by a first call (a new round of speed to lead), a `new_lead` push and a `status` line "Opened again by Anjali: reason". With `p_source` the new enquiry is kept. `lead_not_closed` for an open or won lead, `reason_required` |
| `lead_set_bill(p_lead uuid, p_path text)` | leads | works the lead | The bill photo, uploaded first to `lead-files` at `<lead id>/<name>.jpg` (`file_required`, `invalid_value` outside the lead's folder); null takes it off. A `details` line |
| `lead_jobs(p_lead uuid)` | list: `job_id`, `job_no`, `stage`, `stage_name`, `state`, `can_open` | full or watch | The job made from the lead, for the line "Won · Job 1043 · Installation"; `can_open` false when the person cannot open the job |
| `help_ask(p_lead uuid, p_message text, p_asks text[] = '{}', p_to uuid = null)` | help_requests | works the lead | Ask Anjali to help (`p_to` defaults to the lead's telecaller, else a New leads holder). One open request per lead |
| `help_close(p_request uuid, p_outcome text, p_note text = null, p_next_at timestamptz = null, p_to uuid = null, p_until date = null)` | help_requests | the helper, or `leads.assign` | `back_to_owner` (note and `p_next_at` required), `taken` (she keeps it), `reassigned` (`p_to`), `later` (`p_until`), `lost` (note is the reason), `not_reachable` (hers, Nurture for 30 days) |
| `lead_mark_lost(p_lead uuid, p_reason text, p_note text = null, p_competitor text = null, p_competitor_price numeric = null, p_not_a_fit boolean = false)` | leads | works the lead | Lost, or Disqualified (`p_not_a_fit`), with the reason. Cancels open tasks, visits and checks; sent quotes become `lost` |
| `lead_mark_later(p_lead uuid, p_until date, p_reason text = null)` | leads | works the lead | Nurture until a date: the follow-ups stop; a `whatsapp` check-in (step 1) is due 2 days before at 11 am and a `call_back` (step 2) on the date (Settings, `crm.cadences.nurture`) |
| `lead_mark_won(p_lead uuid, p_price numeric, p_pay_way text, p_token numeric = null, p_token_mode text = null, p_receipt_path text = null, p_bank_amount numeric = null, p_quote uuid = null, p_segment text = 'residential', p_variant text = 'standard')` | jobs | `leads.all`, `leads.assign`, `leads.assigned` or `leads.new`, and works the lead | Won (see "Things to know" 11). Own funds need a booking amount (`p_token`); it needs `p_token_mode` (`upi`, `cash`) and the receipt photo, and becomes a `booking` receipt; a loan needs `p_bank_amount`. `p_quote` becomes `booked` |

**`lead_log` in detail.**

- `p_kind`: `call` (with `p_call`, one of your call records, it is verified from the call log; without, it
  was typed by hand), `whatsapp_call` (never verified), `whatsapp` (a chat: `p_details.sent` lists what was
  sent, such as `brochure`, `quote`, `bill_ask`, `documents_list`; `p_details.from` `customer` with
  `received` for what the customer sent), `site_visit` and `office_visit` (`p_details.met`: who was met,
  `met_by`: the staff member), `note`. A note or chat needs words, a tag or what was sent (`note_required`).
- `p_result` for `call` and `whatsapp_call`: `talked` `no_answer` `busy` `switched_off` `call_back`
  `wrong_number` (`result_required`); ignored for the other kinds.
- `p_details.answers`: lead fields answered (`monthly_bill`, `monthly_units`, `own_house`, `sanctioned_kw`,
  `discom`, `pay_way`, `decider`, `decides_by`, `worry`, `roof_type`...), applied as `lead_update` does and
  written as one `details` line. `p_details.at`: when it happened, up to 7 days back (`invalid_value`
  otherwise); the line sits there. The keys `met`, `met_by`, `at`, `from`, `received`, `sent` and `answers`
  are kept in the line's `detail`.
- `p_next`: `{"type": "call" | "whatsapp" | "office_meeting" | "quote", "at": timestamptz, "owner": uuid or
  null, "reason": text or null, "proposed": true | false}` makes a `follow_up` (`call_back` after Call back,
  `find_number` after Wrong number), `whatsapp`, `meeting` or the lead's one `quote` task, taking the
  proposal's cadence step. `proposed: false` (the person changed the proposal) needs `reason`
  (`reason_required`); `at` is required (`due_required`) and ahead (`next_step_in_past`); another owner
  needs Give leads. `type: "site_visit"` is refused (`use_its_action`). Or a close: `{"close": "nurture",
  "until": date, "reason"}`, `{"close": "lost", "reason", "note"}`, `{"close": "disqualified", "reason"}`.
  Null when another open task already carries the lead.
- `p_task`: the task it answers, closed with the outcome (and its `call_id`). `p_call`: one of your call
  records (`call_not_yours`, `call_logged`); it and the rest of its conversation become `logged`, and the
  line gets `verified` true, the call's time and `detail` `call_id`, `seconds`, `calls`, `direction`,
  `source`.
- Connected (or a visit) on a New lead makes it Contacted; a call on or after a Nurture lead's date brings it
  back and ends its Nurture steps; the lead score is worked out again; an open lead keeps an open task
  (`next_step_required`).

`lead_find_by_phone` returns rows of: `lead_id, name, area, stage, status, owner_id, owner_name,
telecaller_name, can_open, last_activity_at, job_no`.

### Calls and Needs attention

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `calls_sync(p_calls jsonb)` | jsonb | any staff member, for their own phone | Saves call log entries (Things to know 20). `p_calls`: up to 500 of `{"device_id", "phone", "direction", "started_at", "seconds", "sim", "from_arka", "lead_id", "task_id"}`. Returns `{"calls": [{"device_id", "call_id", "lead_id", "lead_name", "status", "seconds", "direction", "started_at"}]}`; `status` `ignored` (and no `call_id`) for a number the person does not see. The same `device_id` again returns the saved call |
| `my_lead_phones()` | list: `phone`, `lead_id`, `job_id`, `name`, `line` | any staff member | The numbers the phone may match: the open and Nurture leads the person works or watches (with second contacts) and the customers of active jobs they see. `line` is the caller card: "Quote sent · with Aryan · decides by Fri" |
| `my_calls_to_log()` | list: `call_id`, `lead_id`, `lead_name`, `phone`, `direction`, `started_at`, `seconds`, `calls` | yourself | Your conversations waiting for an outcome, newest first (`seconds` is the conversation's talk time, `calls` how many calls), after your older ones are settled |
| `needs_attention(p_staff uuid = null)` | list (below) | `leads.all` (everyone's), `leads.watch` (the sales team's and your own), others (your own); another person's list needs `leads.all`, or `leads.watch` for someone who works leads | What broke its time limit (Settings, `crm.sla`): `first_call_late` (30 office minutes after the lead came in), `attempt_overdue` (a follow-up, call back, WhatsApp or number to find 2 hours past due), `outcome_missing` (a conversation 30 minutes after it ended), `survey_unassigned` (a visit with no executive past `assign_by`), `quote_late`, `no_next_action` (an open lead with no open task), `unlogged_calls` (one row per person, `detail` `{"count": n}` of today's); from Build 16 `hot_quiet` (a Hot lead with no contact for a working day) `visit_no_result` (a meeting Arka closed at 8:30 pm, until its result is given; `detail.booking_id`) and `quote_request_late` (a quote request past its due time, for its maker; `detail.request_id`, `detail.state`; its task leaves `quote_late`) |

`needs_attention` returns rows of: `kind, lead_id, lead_name, task_id, call_id, owner_id, owner_name
("Office queue" for none), due_at, late_minutes, detail` (`{"words": "..."}` in plain words for the kinds
other than `unlogged_calls`).

Scheduled (Supabase pg_cron, when the extension is available): `private.calls_settle()` daily at 20:30 IST
(`crm.calls.settle_time`; the day's conversations without an outcome become `unlogged`, the Arka tries get
their folded line), `private.apply_cover()` every 15 minutes (leave cover, working days only),
`private.quotes_expire()` daily at 5:45 IST (the re-quote).

### Visits, surveys and technical checks

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `survey_book(p_lead uuid, p_day date, p_slot text, p_time time = null, p_executive uuid = null, p_confirm boolean = true)` | survey_bookings | works the lead; `leads.assign` books for anyone, an executive only for himself | Books the visit (one open visit per lead). Confirmed when an executive is set and the slot has room, else pencilled. Survey booked |
| `survey_move(p_booking uuid, p_day date, p_slot text, p_time time = null, p_executive uuid = null, p_reason text = null)` | survey_bookings | `leads.assign`; the executive moves his own visit but keeps it | New day, slot, time or executive; pass the executive again to keep him |
| `survey_confirm(p_booking uuid)` | survey_bookings | the executive, or `leads.assign` unless `over_cap` | Pencilled to confirmed |
| `survey_cancel(p_booking uuid, p_reason text)` | survey_bookings | `leads.assign` or the executive | Calls the visit off |
| `visit_log(p_booking uuid, p_result text, p_note text = null, p_tags text[] = '{}', p_next_at timestamptz = null, p_lat float8 = null, p_lng float8 = null)` | survey_bookings | the executive, or `leads.all` | At the visit: `met` or `couldnt_meet` (reason and a next step). The place goes on his trail |
| `survey_record(p_booking uuid, p_data jsonb, p_quote_by text = 'me', p_next_at timestamptz = null)` | surveys | the executive, or `leads.all` | The survey with "How did it go?" (`p_data` keys are the `surveys` columns; `result` required). Survey done; the quotation task is `me`, `office` (queue) or `none` |
| `site_check_ask(p_lead uuid, p_check_at timestamptz, p_what text[], p_note text = null, p_photos text[] = '{}', p_installer uuid = null, p_booking uuid = null)` | site_checks | works the lead | Asks the Project Coordinator (Rajkumar by default; the role key is `installation_lead`) for a date and time; his task and push |
| `site_check_move(p_check uuid, p_check_at timestamptz, p_reason text = null)` | site_checks | the installer (reason required), or whoever works the lead (the asker too while he works it) | A new time; the other person is told |
| `site_check_record(p_check uuid, p_result text, p_changes text = null, p_note text = null, p_photos text[] = '{}', p_new_at timestamptz = null, p_lat float8 = null, p_lng float8 = null)` | site_checks | the installer on it (`site_checks.do`), or `leads.all` | `feasible`, `feasible_with_changes` (`p_changes`), `not_feasible` (reason in `p_note`), or `couldnt_check` (reason and `p_new_at`; stays open) |

### Requirement, quotes and tasks

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `requirement_save(p_lead uuid, p_line uuid = null, p_data jsonb = '{}', p_how text = 'office')` | requirement_lines | works the lead | New line (null `p_line`) or a change; `p_data` keys are the line's columns, plus `name` to name it by hand. Keeps every version; older quotes get `requirement_changed` |
| `quote_add(p_lead uuid, p_data jsonb, p_line uuid = null)` | quotes | `quotes.make` or `leads.all`, and works the lead | Records a quote: `quote_no`, `status` (`sent` by default, or `not_sent`), `system_kw`, `kit`, `price`, `discount`, `net_cost`, `sent_how`, `link_url`, `file_path`, `note`. Discount within the role's limit (`discount_over_limit`). A sent quote gets `valid_until` and starts the proposal follow-ups (Things to know 22) |
| `quote_mark_sent(p_quote uuid, p_quote_no text = null, p_how text = 'by_hand')` | quotes | `quotes.make` or `leads.all`, and works the lead | A quote that went by WhatsApp or by hand; `valid_until` and the follow-ups as above |
| `task_add(p_kind text, p_title text, p_due_at timestamptz = null, p_lead uuid = null, p_job uuid = null, p_owner uuid = null, p_reason text = null, p_queue boolean = false)` | tasks | works the lead or sees the job; for someone else `leads.assign` (lead) or `jobs.all` (job) | A task by hand: `follow_up` `call_back` `understand_call` `visit` `quote` `document` `fix` `other`. A `quote` task with `p_queue` goes to the office queue; one open quote task per lead, due 7 pm by default |
| `task_done(p_task uuid, p_outcome text)` | tasks | its owner, helper or today's cover; `leads.all` or `jobs.all`; on a lead task, someone who works the lead | Done with an outcome (see "Things to know" 6) |
| `task_move(p_task uuid, p_at timestamptz, p_reason text, p_owner uuid = null)` | tasks | the task's owner, helper or cover; `leads.assign`; `leads.all`; and works the lead | Moves a lead follow-up to `p_at` with a reason (`reason_required`, `next_step_in_past`), counted in `moved`, with a `next_action` line; a new owner needs `leads.assign` and gets a `task` push. Visit tasks move with `survey_move`, checks and help requests their own way (`use_its_action`) |
| `task_take(p_task uuid)` | tasks | `quotes.make` or `leads.all`, and works the lead | Takes a quote task from the office queue |
| `task_add_helper(p_task uuid, p_staff uuid)` | tasks | its owner; `leads.assign` or `jobs.all`; on a lead task, someone who works the lead | Adds a helper, who gets a push |
| `my_day(p_staff uuid = null)` | list (below) | yourself; with `tasks.watch` anyone who works leads; with `leads.all` anyone | My Day, in order (Things to know 7) |

`my_day` returns rows of: `task_id, kind, filter_group, title, reason, due_at, status, section, is_late,
paused, is_helper, lead_id, lead_name, lead_area, dots, pay_way, job_id, job_no, customer_name, ref_table,
ref_id, owner_id, outcome, done_at, sort_order`, and since Build 14 `action, attempt, cadence, cadence_step,
cadence_of, tries, cover_for, can_open, source`.

### Jobs, money and service

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `job_step_done(p_step uuid, p_value text = null, p_note text = null, p_proof_path text = null, p_values jsonb = null)` | job_steps | the step's owner, a helper on its task, or `jobs.all` | Done, with the step's proof in `p_values` (table above; `proof_missing`, `invalid_value`, `done_by_ledger`, `payment_due`). Without `p_values` (Build 13) `p_value` and `p_proof_path` fill the first text or number and photo fields and only the locked fields are checked. Sets `undo_until` (30 seconds) and `done_effects` |
| `job_step_undo(p_step uuid)` | job_steps | the person who did it, before `undo_until` | Puts the job back exactly as before that Done (Things to know 9). `undo_expired` after the 30 seconds or with nothing to undo, `undo_blocked` once anything else changed on the job |
| `job_step_reopen(p_step uuid, p_reason text)` | job_steps | the person who did it while the job is in that stage and no other step of the stage was done after it; otherwise `jobs.reopen` | Back to to do with the reason (`reason_required`); its values move into the history line and its task opens again for its owner. A step reopened in a stage already passed can be done there. Not the ledger's milestones (`done_by_ledger`); a step still to do: `invalid_value` |
| `job_step_add(p_job uuid, p_key text, p_reason text)` | job_steps | `jobs.all`, the job's sales executive, or someone holding the step's role | Adds a conditional step by hand (`name_correction`, `load_enhancement`), with its task once the job has reached its start. `invalid_value` for a step without a condition, `already_on_job`, `reason_required` |
| `job_step_skip(p_step uuid, p_reason text)` | job_steps | `jobs.all` | Not needed on this job, or done before the app; writes a `skipped` line |
| `job_next_stage(p_job uuid, p_note text = null)` | jobs | `jobs.all`, or the owner of a step in this stage | Moves on when every required step is done (`steps_open`); makes the next stage's tasks; payments of that stage fall due |
| `job_add_person(p_job uuid, p_staff uuid, p_role text)` | job_people | `jobs.all`; the installation lead may add an `installer` | People on the job |
| `document_mark(p_job uuid, p_kind text, p_status text, p_file_path text = null, p_reason text = null)` | documents | received: whoever sees the documents; verified or rejected: `documents.view` (`loans.files` for the Bank folder) | `received` (file required), `verified`, `rejected` (reason; a task back to the sales executive). An unlisted kind is added |
| `payment_schedule(p_step uuid, p_collect_at timestamptz, p_collector uuid = null, p_reason text = null)` | payment_steps | `money.all`, the collector or the job's sales executive; a new collector needs `money.all` | The date, time and collector; with a reason it is a promise or a slip. Makes the collection task |
| `receipt_record(p_job uuid, p_amount numeric, p_mode text, p_kind text, p_payer text = 'customer', p_details jsonb = '{}', p_step uuid = null)` | collections | as `payment_collect` (`money.all`, the due's collector, the job's sales executive with `money.collect`; `jobs.loans` for the bank's money) | Any amount received, with what it is for: `p_kind` `booking` `advance` `margin` `loan_disbursement` `milestone` `variation` (`refund` only through `receipt_refund`); `p_payer` `customer`, `bank` (with `loan_disbursement` only, by `bank_transfer`) or `other`. `p_details`: cash `receipt_path`; cheque or draft `cheque_no`, `cheque_bank`, `cheque_date`, `cheque_photo_path`; UPI or bank `reference`; any `payer_name`, `note`, `lat`, `lng`. `p_step` names the due it pays first (`invalid_value` for the other side's due); a cheque or draft starts with the person who took it |
| `payment_collect(p_step uuid, p_amount numeric, p_mode text, p_details jsonb = '{}', p_next_at timestamptz = null)` | collections | as before | For Build 13 phones: a `receipt_record` for that due, of its kind (`token` gives `booking`, `balance` `margin`, the bank's `loan_disbursement`, `variation` `variation`, the rest `milestone`). `p_next_at` sets the date for a balance left |
| `receipt_reverse(p_collection uuid, p_reason text)` | collections | `money.all` | No edits, only reversals: a reversing row of the opposite amount (`reverses`), the original marked (`reversed_by`, `reverse_reason`); neither counts. Returns the reversing row. `already_reversed`, `reason_required`; a reversing row or a bounced cheque: `invalid_value` |
| `payment_variation_add(p_job uuid, p_amount numeric, p_reason text, p_due_stage text)` | payment_steps | `money.all` | Extra work the customer agreed to, as a customer due falling due at `p_due_stage` (`amount_required`, `reason_required`, `invalid_value`) |
| `receipt_refund(p_job uuid, p_amount numeric, p_mode text, p_reference text, p_reason text)` | collections | `money.refund` | Pays back credit: a `refund` row of negative amount (`cash`, `upi`, `bank_transfer`, `cheque`; a reference except for cash). Never more than the credit (`refund_over_credit`) |
| `cheque_move(p_collection uuid, p_to text, p_details jsonb = '{}')` | collections | `at_office`, `deposited`: `money.all`, `jobs.all` or whoever holds it; `cleared`, `bounced`: `money.all` | A cheque or demand draft, hand to hand, forward only (not once reversed: `cheque_not_there`). `deposited` needs `deposit_bank`, `deposit_on`, `deposit_slip_path` |
| `collection_verify(p_collection uuid)` | collections | `money.all` | Cash, UPI or bank transfer checked against the bank (not a reversed receipt, a reversing row or a refund: `not_to_verify`) |
| `loan_save(p_job uuid, p_data jsonb = '{}', p_step_done boolean = false, p_note text = null)` | loans | `jobs.loans`, `jobs.all`, or the job's sales executive | Saves loan fields; with `p_step_done` moves the track on. Jan Samarth needs the portal registration and `e_token`; branch visit `officer_name`; sanction `sanction_amount`, `loan_account_no`, `bank_checked_on`; WCR `wcr_sent_on`, `bank_visit_asked_on`; bank payments both bank steps verified. A `sanction_amount` below the bank's planned dues moves the gap to the margin money (Things to know 10) |
| `job_ask_cancel(p_job uuid, p_reason text, p_note text = null)` | job_cancellations | anyone who sees the job | Customer wants to cancel |
| `job_decide_cancel(p_job uuid, p_cancel boolean, p_refund_amount numeric = null, p_refund_how text = null, p_refund_paid_on date = null, p_note text = null)` | job_cancellations | `jobs.cancel` (the owner) | Goes on (`kept`) or cancelled; makes the paperwork, stock return and refund tasks as needed |
| `job_refund_paid(p_job uuid, p_how text, p_paid_on date)` | job_cancellations | `money.refund` | Marks the refund paid |
| `ticket_open(p_job uuid, p_kind text, p_description text, p_category text = null, p_source text = 'call', p_owner uuid = null, p_due_at timestamptz = null)` | service_tickets | anyone who sees the job; another owner needs `jobs.all` | A complaint, AMC visit, portal complaint, inspection defect or first bill check, with its clock; owner defaults to the inventory manager |
| `ticket_close(p_ticket uuid, p_resolution text, p_customer_confirmed boolean = null, p_rating int = null, p_photos text[] = '{}', p_inverter_reading text = null)` | service_tickets | its owner, or `jobs.all` | Closed with what was done |

`can_see_lead(p_lead, p_full)` (`p_full` true: full or watch access; false: any access), `can_see_job`,
`can_see_money`, `can_see_documents(p_job, p_folder)` and `can_see_task` answer true or false for the
signed-in person; row security uses them. `can_work_lead(p_lead)` (full access) guards the lead-files
upload. A job's `telecaller` row in `job_people` no longer opens the job (note 2).

**Every function that changes a lead needs full access** (Build 14 audit; `lead_for_work` or
`lead_access = 'full'`): `lead_update`, `lead_qualify`, `lead_log` (with `lead_log_call` and
`lead_add_note`), `lead_next_proposal`, `lead_set_bill`, `help_ask`, `help_close`, `lead_mark_lost`,
`lead_mark_later`, `lead_mark_won`, `survey_book`, `survey_move`, `survey_confirm`, `survey_cancel`,
`visit_log`, `survey_record`, `site_check_ask`, `site_check_move` (or its installer), `requirement_save`,
`quote_add`, `quote_mark_sent`, `task_add` (on a lead), `task_done` (on a lead), `task_take`,
`task_add_helper` (on a lead), `task_move`. The exceptions: `lead_remind` (full or watch), `lead_assign`
(`leads.assign` with any access), `site_check_record` (the check's installer or `leads.all`), and for anyone
who may add leads `lead_create`, `lead_add_enquiry` and `lead_find_by_phone` (no access to the lead),
`lead_reopen` (`leads.new`, `leads.assign` or `leads.all`). The database's own jobs (`calls_sync` for your
own calls, `calls_settle`, `apply_cover`, `quotes_expire`) change tasks and lines without a person's access.

### People and roles

Roles are edited in Roles and Settings; `public.rights` is the list of ticks, with `area` (`leads`, `jobs`,
`money`, `team`), `position`, `label` and `detail` for the editor. Roles read from `roles` (`position` is
their order; `is_system` marks owner, manager, sales_exec and installation_lead, which the rules name and
which are renamed, never removed). Who holds what: `staff_roles`. Changes go through these functions only.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `role_save(p_role uuid, p_name text, p_rights text[])` | roles | `people.manage` | Adds a role (`p_role` null; the key comes from the name) or changes a role's name and rights. Rights only from `rights` with `scope` `role` (`unknown_right` for a person right), kept in its order. The owner role keeps every `owner_locked` right (`owner_keeps_rights`) |
| `staff_set_right(p_staff uuid, p_right text, p_on boolean)` | void | `people.manage` | Switches a right of one person (`scope` `person`: `leads.watch`, `tasks.watch`) on or off (`unknown_right` for a role right, `not_staff`); written in the activity log (`staff.right`) |
| `staff_set_backup(p_staff uuid, p_backup uuid)` | staff | `people.manage` | Who covers the person's calls when they are away (Things to know 21); null clears it (`not_staff`, `backup_self`); written in the activity log (`staff.backup`) |
| `role_remove(p_role uuid)` | void | `people.manage` | Removes a role nobody holds and no step in `job_step_recipe` uses; not a built-in one |
| `staff_set_roles(p_staff uuid, p_roles uuid[])` | void | `people.manage` | The person's roles, all at once (at least one). Someone active keeps the owner role and you keep `people.manage` |
| `staff_add(p_name text, p_phone text, p_roles uuid[], p_tracked boolean = true)` | staff | `people.manage` | A new person with their roles; the phone may come later (a login needs it) |
| `staff_update(p_staff uuid, p_name text, p_tracked boolean, p_away_preapproved boolean)` | staff | `people.manage` | The name, whether they check in, and whether an away check-in counts as approved (the installation team on sites) |
| `staff_set_photo(p_staff uuid, p_path text)` | staff | yourself, or `people.manage` | The profile photo: `<staff id>/<name>.jpg` in the private `profile-photos` bucket (null takes it off). Everyone in the team can read the bucket; a person uploads into their own folder, `people.manage` into anyone's |
| `recipe_step_update(p_key text, p_title text, p_role text, p_staff uuid, p_due_days int, p_optional boolean, p_move_open boolean = true, p_kind text = null, p_proof jsonb = null)` | job_step_recipe | `settings.edit` | A step's words, its role and (optionally) one named person in the role's place, its days (0 to 180), whether it is optional, its kind (the team's own steps only: `built_in_step`) and its proof (the list replaces the old one; `locked_field`, detail the key, when a locked field is removed or loosened; `invalid_value`, detail the key, for a field out of shape). The open copies on jobs take the words, kind and proof; with `p_move_open` they and their tasks go to the new owner |
| `recipe_step_add(p_stage text, p_title text, p_kind text, p_role text, p_staff uuid, p_due_days int, p_optional boolean = false, p_applies_to text = 'all', p_after text = null, p_proof jsonb = '[]')` | job_step_recipe | `settings.edit` | One of the team's own steps (`custom`, key `custom_<words>`) with its proof (no field of it is locked), after `p_after` or at the stage's end. Running jobs not past the stage get it; those in it get its task |
| `recipe_step_remove(p_key text)` | void | `settings.edit` | Takes one of the team's own steps out: its open copies leave the jobs and their tasks close. Removed completely when never done, else kept as `off` |
| `staff_archive(p_staff uuid, p_name_typed text, p_to uuid = null)` | staff | `people.manage` | Someone who leaves: the name typed to confirm (`name_mismatch`), not yourself (`keep_your_own`), never the last owner (`owner_needed`). Their open work goes to `p_to` (`handover_required` when there is any and `p_to` is null): open and Nurture leads they own or call for (with an `assigned` line), open tasks, steps still to do, dues they collect, open tickets, visits, technical checks and help asked of them; a recipe step that named them goes back to its role; `p_to` gets one `task` push. Then inactive (`active` false, `archived_at`, `archived_by`): no login, out of every picker, the name kept on the history |
| `staff_restore(p_staff uuid)` | staff | `people.manage` | Back to active with their roles; the work handed over stays where it went |
| `staff_delete(p_staff uuid, p_name_typed text)` | void | `people.manage` | Only for someone added by mistake: no row anywhere names them, apart from their own roles and person rights (`has_history`: archive instead). The name typed to confirm (`name_mismatch`); not yourself. A login made for them stays in Supabase Authentication with nobody to sign in as |
| `office_set(p_lat float8, p_lng float8, p_radius_m int, p_name text)` | jsonb | `settings.edit` | The office pin from where the phone is: writes `settings.attendance.office` (`lat`, `lng`, `radius_m`, `name`) and returns it. `radius_invalid` outside 50 to 1000 m, `name_required`, `invalid_value` for a place that is not on the map |
| `settings_update(p_key text, p_patch jsonb)` | jsonb | `settings.edit` | Saves part of a setting (`crm`, `operations`, `attendance`, `company`) and returns the whole setting as saved (Settings, below) |

`staff` gains `archived_at` and `archived_by` (who archived them). The rights list gains `jobs.reopen` (jobs,
"Reopen any step": take back a step done by mistake, at any stage, with a reason), held by the Owner and
Manager roles.

## Settings

`settings.crm`: `first_call_minutes` 5, `first_task_minutes` 60, `follow_up_time` 11:00, `quote_due_time`
19:00, `slots` (morning 10 to 13, afternoon 13 to 16, evening 16 to 19), `visits_per_slot` 2,
`assign_morning_by` 19:00 the day before, `assign_later_by` 13:00 the same day,
`call_before_visit_minutes` 60, `not_reachable_days` 30, `units_per_kw_day` 4.2, `sqft_per_kw` 100,
`dots` (`bill_min` 2500, `decides_within_days` 30, `no_answer_tries` 3, `decides_after_days` 60),
`discount_limits` by role key (telecaller 0, sales_exec 2000, manager 5000).
Since Build 14 `settings.crm` also holds (merged in, the keys already there kept): `default_telecaller`
(null, or an active New leads holder), `quote_valid_days` 15, `calls` (`min_talk_seconds` 20,
`redial_minutes` 15, `settle_time` 20:30), `cadences` (`speed_to_lead` `retry_hours` [1, 3], `days` [1, 3, 7],
`nurture_days` 30, `rounds` 2; `qualification` `days` [2, 5, 10]; `visit_confirmation` `minutes_before` 60,
`retry_minutes` 10; `proposal` `days` [1, 3, 7, 15]; `nurture` `whatsapp_days_before` 2), `limits`
(`attempts_per_day` 3, `min_gap_minutes` 60, `whatsapp_quiet_from` 21:00, `whatsapp_quiet_to` 08:00),
`sla` (`first_call_minutes` 30, `attempt_overdue_minutes` 120, `outcome_missing_minutes` 30) and
`whatsapp`, the texts the app opens WhatsApp with: `intro`, `bill_ask`, `documents_list`, `visit_confirm`,
`quote_follow_up`, `nurture`, `referral_ask`, with `{name}` (the customer's full name), `{staff}`,
`{company}`, `{visit}` (day and time), `{quote_no}` and `{valid_until}`.
`settings.operations`: `cash_plan` (35, 50, 15), `bank_first_percent` 70, `capacity_tolerance_percent` 10,
`portal_age_amber_days` 45, `portal_age_red_days` 60, `ticket_days` (complaint 2, portal_complaint 8,
inspection_defect 15, amc_visit 7, first_bill_check 45). Office hours and days off come from
`settings.attendance`.
`settings.company` (for receipts): `name` "ST Green Energy", `address`, `phone`, `email`, `gstin`, blank until
someone types them.
`settings.attendance.office` (`lat`, `lng`, `radius_m`, `name`) is set with `office_set`. A check-in or
check-out inside the radius reads the office's name ("Office, Sanjay Place"; "Office, " is put in front of a
name that does not start with it); away, the phone sends the area it found in `p_place` and the place reads
"Away, Sikandra, 2.4 km from the office" ("Away, 2.4 km from the office" without one; an away request names
the area). Until the pin is set: the area, else "Phone location".

**Changing Settings** (`settings_update`): the top-level keys of `p_patch` replace the stored ones and the
others stay, so a group (`calls`, `cadences`, `slots`, `whatsapp`...) is sent whole. Every key is checked:
`unknown_setting` (detail: the key) for a setting or key Arka does not know; `invalid_value` (detail: the
key path, such as `calls.min_talk_seconds` or `cadences.proposal.days`) for a value out of its kind or range:
whole numbers and amounts in their ranges, times as `HH:MM`, day lists rising, `weekly_off` days 0 (Sunday)
to 6, templates up to 1000 characters (not blank), `default_telecaller` an active person or null, the cash
plan adding up to 100, `gstin` a GSTIN or blank, the office end after its start, `portal_age_red_days` not
below the amber days, the alert not before the notice. An office in `attendance` keeps the `office_set`
rules (`radius_invalid`, `name_required`). The `crm` keys of contract 4.2 (`default_telecaller`,
`quote_valid_days`, `calls`, `cadences`, `limits`, `sla`, `whatsapp`) are checked whether or not they are
stored yet.

## Demo data (test database only)

`supabase/demo/demo_data.sql`, loaded by the "Load demo data (test database only)" workflow: 30 leads in
every stage, 10 jobs in every stage after booking, tasks due yesterday, today and tomorrow, three technical
checks, a help request on Anjali's My Day, a visit to assign, cheques in several places and two service
tickets. Demo leads carry `form_answers.demo = true`; running it again replaces them. Since Build 14 the
leads follow the new rules: Anjali's own leads wait with her (no owner), the executives book their own
visits, and Satish Kushwaha's visit (Anjali's) waits for an executive. The follow-ups carry their cadences
(speed to lead, the visit confirmation, the proposal follow-ups after each quote, Nurture), quotes have
their `valid_until`, and the phones' call logs bring: Ritu Agrawal (quote R-118, three days ago) tried twice
from the dialpad today, then a six-minute call from Arka logged with her decision day and her worry, the
next action "Follow-up 2 of 4 after the quote" on that day; a four-minute call with Geeta Devi Sharma
waiting for its outcome; a missed call from Ashok Kumar Rathore (a call back and a push for Gaurav); and a
repeat enquiry on WhatsApp from Sunita Chauhan. Its last section, "Build 14: jobs and money", adds step
proof (a load enhancement and an estimate paid, with their photos and numbers) and receipts of several
kinds: the booking amounts, an advance and a reversed receipt, margin money, a loan disbursement, a
variation due and a credit.

## Build 15 (Nov 2026): what is new

Migrations `20261114080000_build15_base.sql` (the rights `view.all` and `tasks.give`, the Founder role, the
names CEO and Operations manager, the shared kinds), `20261114090000_roles_and_reach.sql` (the roles' rights,
View everything, customers, places, the location trail), `20261114100000_job_process.sql` (the job process)
and `20261114110000_leads_and_quotes.sql` (leads and quotes). docs/build-15.md is the contract.

**View everything is read only**: every table's read policy also lets `view.all` read; no function counts it
for a change, so the Founder and anyone holding only View everything are refused every change.

### New tables

| Table | Columns | Read by |
| --- | --- | --- |
| `issues` | `id`, `job_id`, `step_id` (null for the job), `source` (`bank`, `discom`, `portal`, `customer`, `ours`), `type` (`document_missing`, `document_wrong`, `eligibility`, `co_applicant`, `lower_amount`, `connection_dues`, `other`), `note`, `photos`, `raised_by`, `raised_at`, `fixer_id`, `due_on`, `holds_step` (an open one holds its step: Done is `issue_open`), `status` (`open`, `resolved`, `cancelled`), `resolved_by`, `resolved_at`, `resolution_note`, `resolution_photos` | whoever sees the job |
| `trips` | `id`, `staff_id` (who goes), `place_key`, `place_name`, `day`, `status` (`planned`, `done`), `created_by`, `created_at`; one planned trip per person, place and day | the person going, who planned it, `tasks.give`, `jobs.all` |
| `trip_tasks` | `trip_id`, `task_id`; a task is on one planned trip at a time | with its trip |
| `places` | `id`, `kind`, `name`, `lat`, `lng`, `radius_m` (50 to 1000), `active` | the team |
| `location_stops` | `id`, `staff_id`, `day`, `lat`, `lng`, `place_name`, `place_kind`, `place_id`, `lead_id`, `arrived_at`, `left_at`: a tracked person's stops between check-in and check-out, deleted after 7 days (note 46) | the person, `attendance.view_all` |
| `staff_location` | `staff_id`, `last_at`, `lat`, `lng`, `place_name`: the last seen of each tracked person | the person, `attendance.view_all` |

The view `customer_list` (sprint 3a): one row per customer of a won lead, with the latest job's stage and
state, the money due (for those who see it), Won, the last activity, the leads they referred and the open
service tickets.

### New columns

| Column | Notes |
| --- | --- |
| `job_step_recipe.after_keys` text[] | the steps it waits for (above) |
| `job_step_recipe.place` text | `torrent_office`, `dvvnl_office`, `dvvnl_subdivision`, `dvvnl_division`, `bank`, `pm_portal`, `jansamarth`, or null |
| `jobs.discom_subdivision` text | DVVNL jobs: the customer's subdivision, from the DVVNL file step |
| `job_step_recipe.wait_days` integer | a Check step's first check, when it comes before its expected days (`due_days`) |
| `job_steps.waiting_on`, `wait_since`, `wait_days` | the wait of a Check step (table `job_steps`) |
| `documents.lead_id` uuid | a document kept on a lead before it books (note 36); it joins the job at Won |
| `leads.landmark`, `leads.best_time` text | Details (13 Nov) |
| `leads.files_erased_at` timestamptz | when the 12-month erasure removed its documents and photos (note 36) |
| `quotes.option` text | `B`, `C`: a quote offered beside the first (note 31) |
| `quotes.revision` integer, `quotes.replaces` uuid | R2, R3: the quote it replaces |
| `quotes.changes` text | what changed from the quote it replaces, worked out by Arka ("3 kW to 4 kW, price changed") |
| `quotes.state` text | `current`, `replaced`, `booked` |
| `quotes.before_check` boolean | sent while a technical check was open (note 26) |
| `tasks.progress` text | a quote task: where the quote stands (note 32) |
| `lead_list.missing`, `next_owner_name`, `check_id`, `check_at`, `check_owner_name`, `check_late`, `landmark`, `best_time`, `files_erased_at` | the Leads list (notes 25, 26, 28) |

New task kinds: `check` (a wait's check day), `issue` (fix an issue), `message` (a message passed on). New
timeline kinds: `issue`, `wait`, `given`, `trip`, `message`. New document kinds: `digital_approval_letter`,
`feasibility_approval`, `e_token`, `acknowledgement_letter`, `empanelment_letter`, `pre_photo`, `post_photo`,
`jcr`, `margin_receipt`.

### The job process (notes 29, 39 to 43, 49)

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `job_step_check(p_step uuid, p_answer text, p_note text = null, p_next_on date = null, p_issue jsonb = null)` | job_steps | the step's owner, a helper on its task, `jobs.all` | The answer of a check on a wait (`not_a_check_step` for another step): `waiting` with the next check day (`next_check_required`, a later day), the check task moves; `issue` with `p_issue` as `issue_raise` takes it; `done`; `rejected` on `loan_sanctioned` only, with the reason (`reason_required`): the application, the bank file and its submission open again and the loan record goes back to JanSamarth. Each writes a `wait` line |
| `issue_raise(p_job uuid, p_step uuid, p_source text, p_type text, p_note text, p_photos jsonb = '[]', p_fixer uuid = null, p_due_on date = null, p_holds boolean = true)` | issues | whoever works the job | The fixer, unless named: the job's sales executive for what the customer must give or fix, the document coordinator for a wrong document, else the step's owner; due in 3 days (on a working day) unless named, as the app's sheet offers; an `issue` task for the fixer at the end of office hours. Holding its step (unless marked small), the step's task closes: "On hold: issue open" |
| `issue_give(p_issue uuid, p_to uuid, p_reason text)` | issues | `tasks.give` | To another fixer with a one-tap reason (as `task_give`) |
| `issue_resolve(p_issue uuid, p_note text, p_photos jsonb = '[]')` | issues | the fixer, `tasks.give`, `jobs.all` | With a note or a photo (`note_required`); the step comes back to its owner: submit again, or check again now |
| `issue_cancel(p_issue uuid, p_reason text)` | issues | who raised it, `tasks.give`, `jobs.all` | Raised by mistake, with the reason; the step comes back as when resolved |
| `task_give(p_task uuid, p_to uuid, p_reason text, p_scope text = 'task')` | int | `tasks.give` | An outside task (`not_an_outside_task`) to someone else: reasons `going_there`, `free_today`, `away`, `busy`, `knows_officer`, `other`; scope `task`, `job_bank` (every open bank task of the job), `job_discom` (every open DISCOM office task). The step's owner moves with its task; a `given` line; a `task_given` push to both people. Returns how many moved |
| `outside_work(p_staff uuid = null)` | table (`task_id`, `job_id`, `job_no`, `customer`, `step_id`, `step_title`, `place_key`, `place_name`, `carry`, `due_at`, `waiting_days`, `owner_id`, `owner_name`, `trip_id`) | anyone (their own); anyone's for `tasks.give`, `jobs.all`, `view.all` | Every open outside task, with its place, what to carry, the days waiting and its planned trip. With no one named: everyone's the caller may see |
| `outside_along(p_task uuid)` | as `outside_work` | the task's owner; `tasks.give`, `jobs.all`, `view.all` | The other open tasks at the same place: what to take along |
| `trip_plan(p_staff uuid, p_place_key text, p_day date, p_tasks uuid[])` | trips | anyone with their own tasks; `tasks.give` for someone else's, which gives them to the person going | One trip per person, place and day (planning again adds to it); not in the past (`date_in_past`); tasks of that place only (`not_an_outside_task`); a `trip` line on each job |
| `trip_done(p_trip uuid)` | trips | the person going, who planned it, `tasks.give` | The trip over (`trip_not_open` twice); each job's line says how many of its tasks were done there; the rest keep their dates |
| `job_set_installation_lead(p_job uuid, p_staff uuid)` | job_people | `jobs.all` | An active installation lead or installer (`invalid_value`), before the installation is done (`locked`); the installation steps still to do go to him with their tasks |
| `job_team(p_job uuid)` | table (`stage`, `stage_name`, `role_key`, `staff_id`, `staff_name`, `source`) | whoever sees the job, `view.all` | Each stage's people ahead of time; `source` `job` (picked or given for this job), `rule` (the role's person), `ceo` (nobody holds the role) |
| `lead_job_status(p_lead uuid)` | table (`job_id`, `job_no`, `stage`, `stage_name`, `now_text`, `owner_id`, `owner_name`, `owner_phone`, `next_on`) | whoever sees the lead, `view.all` | The status card on a won lead: what is happening now ("On hold: ..." for an open issue, a wait with whom and since when, else the step under way) and whose it is |
| `job_message(p_job uuid, p_text text)` | tasks | whoever sees the job or its lead | A `message` task for today to whoever has the job now (else its sales executive, else the CEO), with a `message` line on the job and the lead (1 to 500 characters, `note_required`) |
| `job_attention()` | table (`kind`, `job_id`, `job_no`, `customer`, `step_id`, `step_title`, `owner_id`, `owner_name`, `due_at`, `late_days`, `detail`) | `jobs.all`, `view.all`, `tasks.give` | The Jobs side of Needs attention: `step_late` (a step's task past its do-by day; not the money steps or a step on hold), `wait_overdue` (a wait past its expected days, or its check day missed), `issue_open` (every open issue) |
| `job_import(p_lead uuid, p_stage text, p_won jsonb, p_receipts jsonb = '[]', p_note text = null)` | jobs | `settings.edit` | A job already running on switch-over day: won as `lead_mark_won` takes `p_won` (`price`, `pay_way`, `token`, `token_mode`, `receipt_path`, `bank_amount`, `quote`, `segment`, `variant`); the steps before `p_stage` (`stage_unknown`) are marked done as "Done before Arka"; each receipt as `receipt_record` takes it plus `received_on`; the money verified at once with `money.all` |

### Roles, customers, places and the location trail

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `place_save(p_place uuid, p_kind text, p_name text, p_lat double precision, p_lng double precision, p_radius_m integer, p_active boolean)` | places | `settings.edit` | Adds a place (`p_place` null) or changes one; radius 50 m to 1 km |
| `location_sync(p_stops jsonb, p_now jsonb)` | int | a tracked person who is checked in (`not_tracked`, `not_checked_in`) | The phone's batch of closed stops `[{lat, lng, arrived_at, left_at, area}]` and where it is now `{lat, lng, at}`; kept within today's check-in, each stop once; returns how many were new |
| `location_day(p_staff uuid, p_day date)` | setof location_stops | yourself; anyone's with `attendance.view_all` or `view.all` | A person's day as stops, in order |
| `team_last_seen()` | table (`staff_id`, `name`, `last_at`, `place_name`, `checked_in`, `silent`) | `attendance.view_all`, `view.all` | One last-seen line per tracked person; `silent` when a checked-in phone has sent nothing for 20 minutes |

### Leads and quotes (notes 23 to 28, 30 to 32, 36, 44; sprint 3b)

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `lead_next_proposal(p_lead uuid, p_result text = null, p_task uuid = null, p_said text = null)` | jsonb | as before | With `p_said` after a Connected call (`wants_visit`, `thinking`, `call_later`, `not_interested`): the next follow-up it proposes (note 24) |
| `quote_add(p_lead uuid, p_data jsonb, p_line uuid = null, p_option text = null, p_replaces uuid = null)` | quotes | as before | Quote numbers Q-0118, Q-0118 B (an option), Q-0118 R2 (a revision of `p_replaces`, which becomes `replaced`); what changed worked out by Arka; marked `before_check` while a technical check is open |
| `quote_attach(p_quote uuid, p_path text)` | quotes | whoever works the lead | The quote's PDF or photo, uploaded first to `lead-files` at `<lead id>/quotes/` (`file_required`) |
| `lead_more(p_lead uuid)` | table | whoever sees the lead | The open technical check and whoever holds the next action, for the Leads list |
| `lead_document_add(p_lead uuid, p_kind text, p_path text)`, `lead_document_remove(p_doc uuid)` | documents, void | whoever works the lead | A document kept before booking, in the lead's folder (`not_a_lead_document` for one on a job) |
| `today_feed(p_since timestamptz = null, p_staff uuid = null, p_limit int = 200)` | table (`at`, `kind`, `staff_id`, `staff_name`, `lead_id`, `job_id`, `title`, `line`) | the CEO, `view.all` | What just happened across the company, newest first (note 44) |
| `lead_intake(p jsonb)` | jsonb | the service key only (edge function `lead-intake`) | A lead from the website or Make.com: a new lead with the telecaller, or a repeat enquiry on the open one |
| `retention_due(p_token text, p_limit int)`, `retention_done(p_token text, p_lead uuid, p_files int)`, `retention_hook(p_url text)` | jsonb | the service key only (edge function `retention`) | The 12-month erasure of the documents and photos of leads that never booked |

### Edge functions

`lead-intake` (header `x-arka-token` equal to the secret `LEAD_INTAKE_TOKEN`; off until it is set),
`retention` (called by the database's nightly job with its own token) and `drive` (the Google Drive test:
`status` for anyone, `test` for `settings.edit`). The steps to connect Drive are docs/ACCOUNTS.md, section 7.

## Build 16 (Nov 2026): what is new

Step 1, the leads (`docs/build-16.md`). Migrations `20261125100000_build16_rating.sql`,
`20261125110000_build16_hot_attention.sql`, `20261125120000_build16_first_call.sql`,
`20261125130000_build16_close_reasons.sql`, `20261125140000_build16_progress.sql` and
`20261125150000_build16_visit_steps.sql`.

### The lead rating (part D1, solution section 2)

| Column | Type | What |
| --- | --- | --- |
| `leads.rating` | text | `hot`, `warm`, `cold`, `not_fit`, or null for a lead nobody has talked to yet (New) |
| `leads.rating_why` | jsonb not null | `{why: [...], risks: [...], ask: [...]}`: the reasons in words; the risks, shown under the rating and never counted; while the fit is not confirmed, the keys still to ask (`own_house`, `monthly_bill`, `decides_by`) |
| `leads.last_talk_at` | timestamptz | The last real conversation: a Connected call, a meeting (a visit or survey line with `met`), a line tagged `replied_whatsapp` |

- Worked out in `private.lead_refresh` after every action that refreshes the lead and every night
  (`arka-lead-dots`, 4:15 am IST). The order: Not a fit (rented house, roof not feasible, Not a fit,
  Disqualified); New (no talk, no rating); Cold (decides after `cold_decides_after_days`, tagged `only_asking`,
  `cold_no_answer_tries` unanswered tries in a row, or `cold_quiet_days` with no talk); Hot (own house, a bill
  of `bill_min` or more, a talk within `hot_talk_within_days`, and a buying sign: decides within
  `hot_decides_within_days`, tagged `asked_quote_or_visit`, a visit booked or done, or `temperature` hot);
  Warm (the rest). Risks: tags `price`, `comparing`, `decider_absent`, and a bank loan with no pre-check.
- `settings.crm.rating`: `bill_min` 2500, `hot_decides_within_days` 15, `hot_talk_within_days` 7,
  `cold_decides_after_days` 60, `cold_no_answer_tries` 3, `cold_quiet_days` 21 (`settings_update('crm', ...)`).
- `lead_list` ends with `rating`, `rating_why`, `last_talk_at`, after every Build 15 column.
- `dots`, `dots_why` and `dots_word` stay filled for Build 15 phones.
- Needs attention: `needs_attention` gains the kind `hot_quiet`, an open Hot lead nobody reached out to for
  `settings.crm.rating.hot_quiet_minutes` office minutes (optional key, default 540, one working day; 30 to
  14400), in the name of whoever works it (the owner, else the telecaller). Its `due_at` is when the limit
  passed; `detail` is `{"words", "touched_at"}`. Older phones show it under a plain heading.
- The follow-ups after a quote go by the rating (`private.quote_days(p_lead)`, read by `private.quote_went` and
  `private.proposal_for`): Hot `settings.crm.rating.hot_quote_days` (optional, default [1, 2, 4, 7]); Cold
  `cold_quote_days` (optional, default [3, 10]); Warm, New and the rest `cadences.proposal.days` (default [1, 3,
  7, 15]). Each list is days after the quote, rising, 1 to 90. A Cold lead whose follow-ups are done gets the
  proposal `{"close": "nurture", "until", "why"}` (Nurture for `cadences.speed_to_lead.nurture_days`, 30) in
  place of the re-quote. The `cadence_of` of the follow-up task carries the length of the lead's own list.
- `private.lead_last_contact(p_lead)`: the last time someone reached out to the customer: a call record (any
  result) or a call, WhatsApp, visit, survey or meeting line by staff. Not `lead_last_touch`, which the erasure
  reads ("anything a person did").
- The app orders each queue by the rating inside one day (Hot, Warm, Cold) and has a Hot queue. The follow-up
  days after a quote by rating (section 2) wait for Step 2, with the quotes.

### The first call form (part D2, solution section 12)

| Column | Type | What |
| --- | --- | --- |
| `leads.size_wanted_kw` | numeric | The size the customer asks for (over 0, up to 500) |
| `leads.system_type` | text | `on_grid`, `hybrid`, `off_grid` |
| `leads.structure` | text | Only when they mention it: `hot_dip` (hot-dip galvanised), `zam` (zinc, aluminium and magnesium coated), `pre_galvanised` |
| `leads.registry` | text | The property papers: `own_name` (the applicant's), `family_name` (a family member's), `none` |
| `leads.bill_same_name` | boolean | The electricity bill in the registry's name |
| `leads.applicant_over_age` | boolean | The applicant is at or over `settings.crm.loan_precheck.max_age` (55) |
| `leads.itr` | boolean | Files income tax returns (asked only with no registry) |
| `leads.precheck` | jsonb | For a bank loan, once the taps are in: `{verdict: fine | note | no, notes: [...]}` (Loan looks fine; Loan possible, with a note; Loan will not work); null otherwise |
| `leads.decides_when` | text | What she tapped: `this_month`, `one_to_three_months`, `later` |
| `leads.first_call_at` | timestamptz | When the first call ended with the form |

- The trigger `leads_answers_fill` (before insert or update of the pre-check's fields, `pay_way` or
  `decides_when`) works out `precheck` with `private.loan_precheck(registry, bill_same_name,
  applicant_over_age, itr)`; with a result, `loan_precheck_done` turns on (the rating's risk goes). A new
  `decides_when` sets `decides_by` (this month: its last day; 1 to 3 months: in 45 days; later: in 120 days)
  unless a day comes in the same change.
- `private.lead_apply` (so `lead_update` and `lead_create` too) takes the new fields, with
  `invalid_value` for a value off its list.
- `lead_first_call(p_lead uuid, p_answers jsonb, p_end jsonb = null)` returns jsonb `{saved, precheck,
  missing, line}`. Who works the lead (full access, an open lead). `p_answers`: `monthly_bill`,
  `size_wanted_kw`, `system_type`, `phase`, `structure`, `own_house`, `pay_way`, `registry`,
  `bill_same_name`, `applicant_over_age`, `itr`, `decides_when`, `decider`; any other key is
  `unknown_answer`. With no `p_end` it saves as she types and logs nothing. With `p_end` (`kind`: `call` or
  `whatsapp_call`; `note`, `tags`, `said`, `next`, `task`, `call`, as `lead_log` takes them) the call ends: the musts (the bill, own house,
  how they pay, when they decide; a house that is not their own is enough) or `answers_required` with the
  keys in `details`, unless `next.close` closes the lead; then `first_call_at`, a `details` line "First
  call: bill ₹4,200 a month, 4 kW on-grid, ..." and the Connected call through `lead_log`.
- `settings.crm.loan_precheck`: `max_age` 55 (18 to 100).
- `lead_list` ends with `size_wanted_kw`, `system_type`, `structure`, `registry`, `bill_same_name`,
  `applicant_over_age`, `itr`, `precheck`, `decides_when`, `first_call_at`, after the rating.

### Closing a lead with a reason (part D3, solution section 13)

| Column | Type | What |
| --- | --- | --- |
| `leads.close_reason_key` | text | The key of the reason in `settings.crm.close_reasons`, so closes can be counted; null when a typed reason matches none |
| `leads.close_facts` | jsonb not null | What the reason asked: `budget`, `installer`, `price`, `why_bought` (`price`, `brand`, `known_person`, `faster`), `until`, `bank`, `paper` (`registry`, `itr`, `both`), `which`, `what`, `words` |

- `settings.crm.close_reasons`: a map by key of `{group, label, closes, asks, order, retired}`. Groups:
  `price`, `competitor`, `timing`, `interest`, `finance`, `eligibility`, `site`, `contact`, `our_side`,
  `other`. `closes`: `lost`, `nurture`, `disqualified`, or `pick` (Other: the person picks). Twenty
  reasons to start, from `price_over_budget` to `other`. A retired reason stays on old leads.
- The settings check knows three more kinds of value: `bool`, `enum` (one of `values`) and `strings`
  (some of `values`).
- `lead_close(p_lead uuid, p_reason text, p_facts jsonb = '{}', p_note text = null)` returns the lead. Who
  works the lead. `p_reason` a key that is not retired, else `unknown_reason`; `p_facts` only what the
  reason asks (`invalid_value` with the key otherwise); a Nurture reason needs `until`, a day after today
  (`date_required`); Other needs `words` (`reason_required`) and `closes` (`invalid_value`). It closes
  through `lead_mark_lost` (Lost, or Disqualified) or `lead_mark_later` (Nurture) with the reason's words,
  then keeps the key and the facts; `installer` and `price` fill `competitor` and `competitor_price`.
- `lead_mark_lost` and `lead_mark_later` stay for old phones: the trigger `leads_close_key_fill` counts a
  typed reason under the reason whose label it matches (case does not matter).
- `close_installers()` returns text[]: the installers named before, most named first, at most 30; for
  whoever works leads.
- `lead_list` ends with `close_reason_key`, `close_facts`, after the first call answers.

### Progress in place of the stage line (part E1, solution section 3)

- The stage words change: `survey_booked` is Visit booked, `survey_done` is Visit done (`stage_names`).
  The stage stays as "the furthest point reached".
- `lead_progress(p_lead uuid)` returns jsonb `{contact, visit, survey, quote, booking}`, one line per fact,
  for whoever may open the lead (`not_allowed` otherwise): contact `not_reached {tries}` or `connected {at,
  by}`; visit `not_booked`, `booked {at, status, by}`, `done {at, by}`, `not_there {at, by}`; survey (the
  technical survey, null unless asked) `asked` or `done {at, by, result}`; quote `not_asked`, `to_make {by,
  due}`, `sent {no, amount, valid_until, at, before_visit}`; booking `open {decides_by}` or `won {at}`.
- `lead_visit_facts(p_lead uuid)` returns `(visit_state, quote_before_visit)` for a lead the person may
  open (no row otherwise); `lead_list` ends with `visit_state` (`not_booked`, `booked`, `done`,
  `not_there`) and `quote_before_visit`, through it.

### The site visit step by step (part F1, solution sections 4 and 5)

New on `survey_bookings`: `confirm_result` (`confirmed`, `other_time`, `no_answer`, `go_anyway`,
`not_reachable`), `confirm_tries`, `left_at`, `left_lat`, `left_lng`, `reached_distance_m`, `code_state`
(`off`, `sent`, `ok`, `skipped`), `code_skip_reason` (`no_whatsapp`, `phone_away`, `not_arrived`, `refused`,
`no_network`, `code_off`), `proof_path`, `meeting_started_at`, `meeting_ended_at`, `verified`,
`wait_started_at`, `moves_by_customer`, `moves_by_us`, `missed_reason` (`not_reachable`, `not_there`),
`late_minutes`, `handed_from`.

Each step is for the visit's executive, or whoever gives leads out or sees every lead, on an open visit of
an open or Nurture lead (`visit_not_open`, `lead_closed` otherwise); each returns the booking:

| Function | What |
| --- | --- |
| `visit_confirm(p_booking, p_result, p_day = null, p_slot = null, p_time = null, p_reason = null)` | The call before leaving: `confirmed`; `no_answer` (a try counted); `go_anyway`; `not_reachable` (Couldn't meet, a call today to book it again); `other_time` (moved to the day and slot, counted as moved by the customer) |
| `visit_leave(p_booking, p_lat = null, p_lng = null)` | Start the trip; one trip at a time for the executive (`trip_open`) |
| `visit_reach(p_booking, p_lat = null, p_lng = null)` | I have reached: the distance to the site's pin, or this place becomes the pin; `code_state` `sent` when `crm.visit_code.on`, else `off` |
| `visit_code_check(p_booking, p_code)` | `code_off` while the switch is off: the code waits for the WhatsApp updates number and its server function |
| `visit_start_without_code(p_booking, p_reason, p_photo)` | The meeting without the code: after I have reached (`not_reached`), with a reason and the photo's path (`proof_required`); Not verified |
| `visit_wait(p_booking)` | Customer not here: the wait clock (`meeting_started` once the meeting runs) |
| `visit_end(p_booking, p_result, p_note = null)` | `met` (the meeting started first, `meeting_not_started`); `not_there` (after `crm.visit.wait_minutes`, `wait_not_over` before; Couldn't meet with a call today to book it again) |
| `visit_late(p_booking, p_minutes)` | Running late, 5 to 240 minutes |
| `visit_hand_over(p_booking, p_to, p_reason)` | Cannot go: to another executive, counted as moved by us |

- `settings.crm.visit_code`: `on` false, `surveys` false. `settings.crm.visit`: `wait_minutes` 15,
  `reach_radius_m` 200.
- Lines on the timeline (`survey`): on the way, reached (with the metres), the meeting started not
  verified, the meeting ended with its minutes (result `met`, so the rating counts it as a talk).

### The visit across the day (part F1, the rest; solution sections 4 and 11)

Migration `20261125160000_build16_visit_day.sql`.

- `survey_bookings.left_open` (boolean, default false): the meeting was never ended, so Arka closed it at
  8:30 pm (pg_cron `arka-visits-close`, `private.visits_close_open()`) as met with `outcome_note` "No result
  given". Needs attention lists it as `visit_no_result` for the executive until a `surveys` row exists for the
  booking.
- The call before leaving (`tasks.kind` `call_before_visit`) closes itself as done when the visit is confirmed
  on the call, when he goes anyway after no answer, or when the trip starts (trigger
  `survey_bookings_tasks_follow`).
- The rating's risks gain "Moved the visit 2 times" when the customer moved the lead's visits twice.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `visit_move(p_booking uuid, p_day date, p_slot text, p_time time = null, p_executive uuid = null, p_reason text = null, p_by text = 'customer')` | survey_bookings | as `survey_move` | Moves the visit and says who asked: `customer` (counted in `moves_by_customer`, `confirm_result` `other_time`) or `us` (`moves_by_us`); `invalid_value` otherwise |

### The end of the meeting and the quote desk (parts F2 and Step 2 C; solution sections 6, 7 and 15)

Migration `20261125170000_build16_meeting_and_quote_desk.sql`.

- Right `quotes.desk` ("Quote desk", area leads), given to the CEO's role (`owner`). The quote desk is the first
  active person holding it (the CEO first), else the CEO (`private.quote_desk_owner()`).
- `surveys` gains `no_photos_reason` (`price_first`, `roof_locked`, `another_day`, `other`), `no_photos_words`
  and `ready` (`ready`, `needs_time`, `not_now`). A quote made after the latest survey had no photos is an
  estimate (`quotes.is_estimate`, trigger `quotes_estimate_fill`): "Estimate, roof not seen".

**quote_requests** (row security: its asker or maker, `quotes.desk`, `leads.all`, `view.all`, or who can see the
lead; live)

| Column | Type | Notes |
| --- | --- | --- |
| id | uuid | |
| lead_id, booking_id | uuid | the meeting it came from, when it did |
| asked_by, asked_at | uuid, timestamptz | |
| maker_id | uuid | the quote desk at first, then whoever it was given to |
| assigned_by, assigned_at | uuid, timestamptz | who gave it on, and when |
| due_at | timestamptz | asked before 4 pm on a working day: 7 pm that day; else noon the next working day; urgent: within 2 office hours |
| state | text | `asked`, `making` (Being made), `ready` (made, the asker sends it), `sent`, `cancelled` |
| urgent | boolean | |
| budget | numeric | the customer's budget |
| send_by | text | `asker` (default) or `maker`: who sends the finished quote |
| note | text | |
| quote_id, task_id | uuid | the quote made; the maker's task (`tasks.kind` `quote`, `ref_table` `quote_requests`) |
| done_at, cancel_reason, updated_at | | |

A quote made for the lead while a request is open (trigger `quotes_requests_follow`) makes it `sent` when it
went out, else `ready`: with `send_by` asker the maker's task is done and the asker gets "Send the quote"
(closed when the quote is marked sent, and the request turns `sent`).

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `meeting_end(p_booking uuid, p_data jsonb)` | jsonb `{survey, quote, request, task}` | the visit's executive (`leads.assign`, `leads.all`) | Ends the meeting and records it (`survey_record`): `photos` by group (musts: `house_front` 1, `roof_corners` 2, `meter_bill` 1) or `no_photos` `{reason, words}` (`photos_required`); the requirement saved (`requirement_required`); both skipped with `close` true; `ready` and `decides_on` (a follow-up that day; Not now: in 30 days); `quote` `now` or `me` (his quote task), `office` (a quote request with `quote_note`, `budget`, `urgent`, `send_by`); `notes`; `result` (default `feasible`). Also gives the result of a meeting Arka closed at 8:30 pm |
| `quote_request_add(p_lead uuid, p_data jsonb = '{}', p_booking uuid = null)` | quote_requests | works the lead | A quote request to the quote desk, with the maker's task; one open a lead (`request_open`); `no_quote_desk` when nobody holds it |
| `quote_request_assign(p_request uuid, p_to uuid, p_due timestamptz = null, p_note text = null)` | quote_requests | `quotes.desk` or `leads.all` | Gives it to someone who makes quotes (`not_a_maker` otherwise), with a new due time if given; the task moves |
| `quote_request_start(p_request uuid)` | quote_requests | its maker, `quotes.desk`, `leads.all` | Being made |
| `quote_request_cancel(p_request uuid, p_reason text)` | quote_requests | its asker, `quotes.desk`, `leads.all` | Called off with the reason (`reason_required`); its task is cancelled |

### The site's location (part F3, solution section 16)

Migration `20261125180000_build16_location.sql`; server function `maps-link`.

- `leads` gains `pin_source` (`pasted`, `shared`, `typed`, `site`), `pin_text` (as pasted, up to 500), `pin_set_by`,
  `pin_set_at`, `pin_confirmed_at`; `lead_list` carries them, appended. `leads.lat`, `leads.lng` stay the pin.
- `survey_bookings.pin_moved_m`: how far the executive moved the pin at that visit (over 1 km: the CEO's list).
- `visit_reach` now confirms a pasted pin reached within `crm.visit.reach_radius_m`, and a pin set there is
  `site` and confirmed.
- Settings: `crm.location.far_km` (5 to 500, default 60): the warning in the app for a location far from the
  office; `crm.whatsapp.location_ask` (optional): the saved message that asks for the location.
- `maps-link` (POST `{url}` with the login): opens a short map link (maps.app.goo.gl, goo.gl, g.co) and answers
  `{url, lat, lng}` (lat null when the long link has no pin); errors `not_logged_in`, `bad_request`,
  `not_a_map_link`, `link_failed`.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `lead_set_location(p_lead uuid, p_lat float8, p_lng float8, p_source text = 'pasted', p_text text = null, p_replace boolean = false)` | leads | works the lead | Sets the pin from what the customer sent (`pasted`, `shared`, `typed`); `outside_india` refused; a pin confirmed at the site needs `p_replace` (`pin_confirmed`); the timeline keeps the old pin |
| `visit_move_pin(p_booking uuid)` | survey_bookings | the visit's executive, `leads.all` | Moves the lead's pin to where he reached (`not_reached` before I have reached), confirmed at the site; the move in `pin_moved_m` |

### Push notifications (part G1, note 33)

Migration `20261125190000_build16_push.sql`; server function `push`.

- **push_devices** (token, staff_id, platform `android` or `windows`, updated_at): a phone's Firebase token;
  each person reads only their own (push tokens stay personal, like notifications).
- `notifications.pushed_at`: when the server function sent it. What rings (`private.push_kinds()`, and the
  phone's own policy): `new_lead`, `missed_call`, `time_to_leave` (the call before leaving that just fell due,
  made by the job each minute), `quote_request` (its maker, on a new request or when it is given on), `dial`.
- The job `arka-push` (each minute, pg_cron) makes the time to leave notices and calls the function through
  pg_net only when something waits; the function reads `push_due(p_token)`, sends with the Firebase service
  account (the function's secret `FIREBASE_SERVICE_ACCOUNT_JSON`), and reports `push_done(p_token, p_ids,
  p_gone)`; `push_hook(p_url)` keeps its address. These three are for the service role only.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `push_register(p_token text, p_platform text = 'android')` | void | anyone signed in | The phone's token, for its person |
| `push_unregister(p_token text)` | void | its person | Forgets the token |
| `dial_on_phone(p_lead uuid, p_phone text)` | boolean | works the lead | Call on the tablet: a `dial` notice for the person's own phone, which dials; false without an Android phone registered |

### The technical survey (Step 2 D, solution section 8)

Migration `20261125200000_build16_tech_survey.sql`.

- `site_checks` gains `left_at`, `left_lat`, `left_lng`, `reached_distance_m` and `form` (jsonb, the guided form).
- A new survey notifies its technician (`notifications.kind` `site_check`, which rings and is pushed).

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `site_check_leave(p_check uuid, p_lat float8 = null, p_lng float8 = null)` | site_checks | its technician, `leads.all` | On the way, with the place |
| `site_check_reach(p_check uuid, p_lat float8 = null, p_lng float8 = null)` | site_checks | as above | Reached, checked against the site's pin (`reached_distance_m`); with no pin, this place becomes it |
| `site_check_survey(p_check uuid, p_form jsonb)` | site_checks | as above | Merges the guided form: `roof_type`, `roof_length_ft`, `roof_width_ft`, `direction`, `building_height_ft`, `parapet_height_ft`, `shade`, `roof_objects`, `structure_needed`, `inverter_spot`, `board_spot`, `cable_route`, `cable_length_m`, `earthing`, `phase`, `sanctioned_kw`, `meter_distance_m`, `stairs`, `lifting_path`, `fits_kw`, `notes`, `photos` (by group); `unknown_answer` for any other key |

The result is recorded as before with `site_check_record`.

## Build 17 (Nov 2026): what is new

The quote maker (request R54; `docs/build-17.md`; the solution `docs/leads-visits-quotes.md`, sections 18 to 20).

### The product list (piece Q2a, solution sections 19 and 20)

Migration `20261127100000_build17_products.sql`. One list for every phone and PC. Everyone reads it (row security:
staff and `view.all`; live); nobody writes the tables: the functions below need the right `products.edit` ("Edit
the product list", area leads, given to the CEO's role). Filled once from Quote Maker v2.11's list with Bharat's rules
(25 makes, 125 models, 12 kits).

Categories: `panel`, `inverter`, `battery`, `structure`, `cable`, `box` (ACDB and DCDB), `earthing`, `extra`.

**product_brands** (the makes)

| Column | Type | Notes |
| --- | --- | --- |
| id | uuid | |
| category | text | one of the categories |
| name | text | unique in its category, whatever the case |
| why | text | the line the full PDF prints ("India's largest panel maker") |
| warranty_years, power_years | numeric | what its models take unless they say otherwise; power years for panels |
| is_default | boolean | one a category (Deye for inverters) |
| retired | boolean | not offered, kept on old quotes |
| position | int | the order set by hand |
| made_by, made_at, updated_by, updated_at | | |

**products** (the models)

| Column | Type | Notes |
| --- | --- | --- |
| id, brand_id | uuid | |
| category | text | the make's |
| label | text | the words in the dropdown, unique in the make ("580 W TOPCon bifacial, DCR"; "3 kW on-grid, single phase") |
| specs | jsonb | what the category asks (below) |
| warranty_years, power_years | numeric | null: the make's |
| is_default, retired, position | | one default model a category |
| price | numeric | waits for Bharat's prices (stage 3) |
| made_by, made_at, updated_by, updated_at | | |

The specs by category (`private.product_spec`): panel `watt` (a must), `cell` (`mono_perc`, `topcon`, `hjt`, `poly`,
`other`), `bifacial`, `dcr`, `almm`, `spec`; inverter `kw`, `type` (`on_grid`, `hybrid`, `off_grid`, `micro`), `phase`
(`single`, `three`; the three a must), `max_kw`, `volt`, `monitoring`; battery `kwh`, `chem` (`lithium`, `lead_acid`; a
must), `volt`, `ah`, `model`; structure `material` (`zam`, `hdg`, `pregi`, `alu`, `other`; a must), `size`, `width_mm`,
`mounting` (`standard`, `elevated`), `psg_ok` (on the PM Surya Ghar list); cable `kind` (`ac`, `dc`; a must), `copper`,
`sqmm`; box `box` (`acdb`, `dcdb`, `both`; a must), `surge`, `phase`; earthing `rod` (`gi`, `copper`) and `length_m` (both
a must); extra `unit` (`nos`, `m`, `set`). Every category also takes `spec`, a free line.

**quote_kits**: `id`, `name` (Arka writes "3 kW on-grid: Waaree 580 W x 6, Deye 3 kW" when none is typed),
`system_type` (`on_grid`, `hybrid`, `off_grid`), `system_kw`, `phase` (null: any), `parts` jsonb (`panel` {product_id,
count}, `inverter` {product_id}, `battery` {product_id, count}, `structure` {product_id}, `earthing` {product_id,
pits}, `cable` {makes}, `box` {makes}), `price` (stage 2, later), `retired`, `position`, made and updated.

**product_aliases**: what the office decided about a part typed in quotes: `category`, `typed` (lower case, single
spaces; unique with the category), `product_id`, `state` (`same_as` a model, `left` out of the list, `added` as a
model), `made_by`, `made_at`.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `product_brand_save(p_brand uuid, p_data jsonb)` | product_brands | `products.edit` | A make, new (p_brand null; `category` and `name`) or changed (`name`, `why`, `warranty_years`, `power_years`, `position`); `name_taken`, `name_required` |
| `product_save(p_product uuid, p_data jsonb)` | products | `products.edit` | A model, new (p_product null; `brand_id`) or changed: `label` (Arka writes one from the specs when empty), `specs` (checked by category: `invalid_value`), `warranty_years`, `power_years`, `position`; `name_taken`, `label_required` |
| `products_add(p_rows jsonb)` | jsonb `{added, brands, skipped}` | `products.edit` | Paste a list and Add to our list: rows `{category, brand, label, specs, warranty_years, power_years, typed}`; a new make is added, a model already there skipped, `typed` marked added |
| `product_retire(p_kind text, p_id uuid, p_retired boolean = true)` | void | `products.edit` | Retires (or brings back) a `brand`, `product` or `kit`; a retired default stops being the default |
| `product_default(p_kind text, p_id uuid)` | void | `products.edit` | The default `brand` or `product` of its category, one at a time |
| `quote_kit_save(p_kit uuid, p_data jsonb)` | quote_kits | `products.edit` | A kit, new or changed: `name`, `system_type`, `system_kw`, `phase`, `parts` (each product of its part's category), `position` |
| `product_alias_set(p_category text, p_typed text, p_state text, p_product uuid = null)` | product_aliases | `products.edit` | A typed part is `same_as` a model, or `left` |

### The quote maker: options, numbers, who makes the quote by when (pieces Q1 and Q3, solution section 20)

Migration `20261127110000_build17_quote_maker.sql`.

- One option of the customer's quote file is one **requirement line**, holding both halves of the quote. New
  columns: `letter` (null for the first option, A; then `B` to `Z`, given at the first save, never reused), `parts`
  jsonb (what was picked, a copy, below), `kit_id`, `price` (typed, before the discount), `discount`, `terms` jsonb
  (the subsidy, the payments, the warranty years as changed for this quote; read by the app's PDF), `pdf_kind`
  (`short`, `full`; null: Settings), `asked` (what the customer asked to change). When `parts` is saved the old part
  columns follow from it (`private.parts_columns`), unless they are sent too: `panel_brand`, `panel_watt`,
  `panel_cell`, `panel_module`, `panel_dcr`, `panel_count`, `panel_in_list`, the inverter's, the structure's and, on
  hybrid and off-grid, the battery's. `requirement_lines` joins the live feed.
- `parts`: `panel` {product_id, brand, label, watt, cell, bifacial, dcr, count, typed, text, warranty_years,
  power_years, auto}; `inverter` {product_id, brand, label, kw, type, phase, auto, typed, text, warranty_years};
  `battery` {product_id, brand, label, kwh, chem, count, ...}; `structure` {product_id, label, material, width_mm,
  height (`4x6`, `6x8`, `8x10`, `custom`), mounting, legs, warranty_years}; `cable` {makes, sqmm, sqmm_auto, scope
  (`acdc`, `ac`, `dc`, `none`)}; `box` {makes}; `earthing` {product_id, rod, length_m, pits}; `extras` [{product_id,
  label, count, unit, typed, text}]; `left_out` [part keys the customer brings himself]. A part typed as Not in our
  list has `typed` true and its words in `text`.
- `leads.quote_file_no`: the customer's quote file, STG/Q/26-27/0124, given at the first save on the lead
  (`private.quote_file_for`) from `quote_counters` (one running number a financial year, April to March; read by
  `settings.edit` and `view.all`), starting at Settings' next number in its year. `lead_list` carries it.
- `quotes` gains `parts`, `terms` and `pdf_kind`: the copy of the line when the quote was made. A quote's number is
  the file, the letter after a hyphen and Rev n for a changed sent quote: `STG/Q/26-27/0124-B Rev 2`
  (`private.quote_no_for`). Quotes of Build 15 and 16 keep their Q- numbers. When one quote is booked, the lead's
  other current quotes close as `lost` with the note "Not chosen" (trigger `quotes_booked_others`).
- `quote_requests` gains `line_id` (the option to quote) and `due_hours`. The due times (request R53):
  `private.quote_due` (his own quote; also every quote task's default) is today 7 pm until 5 pm, then 12 pm the
  next working day; `private.quote_office_due(p_at, p_hours)` lands whole days at the same time on the next
  working day and counts fewer hours in office hours only; `private.quote_request_due` is 24 hours.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `requirement_save(p_lead uuid, p_line uuid = null, p_data jsonb = '{}', p_how text = 'office')` | requirement_lines | works the lead | As before, with the keys `parts`, `kit_id`, `price`, `discount` (`discount_over_limit`), `terms`, `pdf_kind`, `asked`; `copy_of` starts a new option from another; gives the letter and the file number. `pdf_kind` alone (Short or Full) is no new version, so a sent quote stays the same quote |
| `quote_issue(p_line uuid, p_data jsonb = '{}')` | quotes | works the lead | The quote of an option, ready for its PDF: `quote_incomplete` with what is missing (`size`, `type`, `panels`, `inverter`, `battery` on hybrid, `price`) in its detail; a draft never sent is changed in place; a sent quote with nothing changed comes back as it is (Send again); a sent quote whose option changed goes out as the next revision, the old one `replaced`, with `changes` in words ("HDG to ZAM; ₹1,91,000 to ₹1,98,000"). Marked sent with `quote_mark_sent` |
| `quote_finish_later(p_lead uuid, p_data jsonb)` | jsonb `{task, request, due_at}` | works the lead | `who` `me`: his quote task, due at `due_at` (`date_in_past`) or by the rule; `office`: a quote request with `due_hours` (24 by default; fewer is urgent), `note`, `budget`, `send_by`, `line_id` |
| `quote_request_add(p_lead uuid, p_data jsonb = '{}', p_booking uuid = null)` | quote_requests | works the lead | As in Build 16, with `due_hours` and `line_id`; an old phone's `urgent` true alone is 2 office hours |
| `meeting_end(p_booking uuid, p_data jsonb)` | jsonb | as before | As in Build 16, with `quote_due_at` for `me` and `now` and `due_hours`, `line_id` for `office` |
| `quote_due_times()` | jsonb `{today, tomorrow, own_default, office: [{hours, at}]}` | staff | The due times each choice gives now, for the tiles; `today` is null after its time |
| `product_typed_list(p_days int = 7)` | table (category, typed, words, times, leads, last_at, last_by) | `products.edit` | The parts typed as Not in our list in the last days, by what was typed, less what the office already decided |

## Build 18 (Nov 2026): what is new

### The products offered for now (piece Q1, request R68)

Migration `20261129100000_build18_products.sql`: only the panels and inverters he listed are offered (the rest are
retired, kept on old quotes): Waaree 585 W (the default), 605 W and 615 W DCR; Adani 620 W DCR and 630 W non-DCR;
Reliance 710 W non-DCR; Premier Energies 600 W and 620 W DCR; Deye on-grid (31 models) and hybrid (21) from his two
lists, the model and the MPPTs in `specs.spec`, on-grid 10 years up to 10 kW and 8 above; Havells Enviro GTi 2 to 5
kW. ZAM structure 25 years. The starting kits move to the Waaree 585 W and the smallest Deye that fits. No prices.

### Follow-ups that cannot be gamed (part F, solution section 21)

Migration `20261129110000_build18_follow_ups.sql`. One switch, `crm.follow_ups.on` (true), turns the rules off and
Arka works as before (the tests of the builds before it run with it off).

- `tasks` gains `due_first` (the day it was due: set on insert by `tasks_due_first`, by the customer's day and by a
  woken wait, never by a move; late counts from it), `moved_by_us`, `moved_by_customer`, `waits_on` (the quote or
  technical check task it waits on) and `rescued_at`. One more kind: `collect_booking`.
- `task_move(p_task, p_at, p_reason, p_owner = null, p_kind = null)`: `customer` (a conversation in the last 24
  hours, up to 30 days: `talk_first`, `nurture_instead`; the day becomes `due_first`), `mine` (once, to the next
  working day: `moved_already`, `too_far`; `due_first` stays), `waiting` (the lead's open quote or technical check:
  `nothing_to_wait_on`; it wakes when that closes, trigger `tasks_wake_waiting`), `not_reachable` (`try_instead`),
  `give` (another person, the same time: no move; its late minutes go on the line). Old phones send no kind: the
  reason picks it (Customer asked, Not reachable, My schedule, Waiting on a document; anything else is `mine`).
- `lead_log` (Build 15's is `private.lead_log_b15`, wrapped): a line dated back 24 hours at most (`too_far_back`); a
  typed No answer, Busy or Switched off (no call record) is a `note` line ("Typed call by Aryan: No answer, not
  counted as a try", `detail.typed_try`) that closes nothing and sets no next action; a dated next action is 30 days
  away at most on an open lead (`nurture_instead`), and past the next working day it needs a conversation in the last
  24 hours or the plan's own day (`talk_first`); Nurture and Lost need a conversation in the last 7 days unless Arka
  proposed the close (`talk_first`). A conversation (`private.spoke_since`): a Connected or call-back call, a met
  visit, an office visit, a WhatsApp from the customer, or a call record with talk time. Next action type
  `collect_booking` makes Collect the booking, due within 3 days (`too_far`); a log never closes it (a new next action
  cancels it).
- `p_details.said` takes eight picks: `ready_to_book`, `wants_visit`, `wants_quote`, `thinking`, `family_money`,
  `comparing`, `call_later`, `not_interested`. `lead_next_proposal` (through `private.proposal_for`, Build 16's is
  `proposal_for_b16`): Collect the booking, the quote (Revise when one is out), a call in 2 days, a call the next day,
  and for thinking the call on the decision day (asked when unknown; past 30 days, Nurture). Ready to book, waiting on
  family or money and comparing add their tags; the rating shows the last two as risks, and the customer asking 3
  times to move a follow-up too.
- `lead_close` (Build 16's is `lead_close_b16`): the reasons of the groups price, competitor, timing, interest and
  finance need a conversation in the last 7 days (`talk_first`); `lead_mark_later` and `lead_mark_lost` (not
  Disqualified) too. `task_done` refuses `collect_booking` (`use_its_action`); Won closes it (Booked), Nurture and
  the closes cancel it (trigger `leads_collect_booking_follow`).
- The rating (`private.lead_refresh`): Hot cools, and No talk for 21 days makes Cold, only when a try Arka saw came
  after those days; typed tries are not counted.
- Needs attention: `attempt_overdue` shows once the time shown has passed, with `due_at` the day it was due (late
  minutes from it); a waiting follow-up is not late; Collect the booking is late like a follow-up.
- `private.follow_ups_rescue()` (hourly, `arka-follow-ups-rescue`): a follow-up 2 working days past its due day (due
  in the last 30 days) gets a help request to the first active watcher of the sales team (the CEO for her own), once
  (`rescued_at`); its owner is told.
- `spot_checks` (row security: the checker, `leads.all`, `leads.watch`, `view.all`): `private.spot_checks_pick()`
  (Mondays 10:07 am IST, `arka-spot-checks`) picks `spot_checks_per_week` Connected calls or met visits of each
  person who works leads (not the CEO) from the last 7 days, one lead a month at most; joins the live feed.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `task_move(p_task uuid, p_at timestamptz, p_reason text, p_owner uuid = null, p_kind text = null)` | tasks | as before | Above |
| `spot_checks_open()` | table (id, lead_id, lead_name, phone, staff_id, staff_name, what, happened_at, picked_at) | staff | The checks waiting for the signed-in person |
| `spot_check_done(p_check uuid, p_result text, p_note text = null)` | spot_checks | the checker, `leads.all` | `confirmed`, `nobody_came`, `not_happy` (a note is a must: `note_required`), `not_reached`; a line on the lead; the two bad ones notify the CEO; `check_done` |
| `scorecard(p_from date = null, p_to date = null)` | table (staff_id, name, due, on_time, moved_by_us, late_now, calls, typed, first_calls, first_call_minutes, visits, closed_lost, closed_later, spot_checked, spot_flagged) | staff | One row a person who works leads (everyone for `leads.all`, `leads.watch`, `view.all`; else one's own), the last 7 days to yesterday by default |

Settings, Sales: `follow_ups` {on true, customer_window_hours 24, customer_max_days 30, typed_back_hours 24,
conversation_days 7, rescue_after_days 2, spot_checks_per_week 2 (0: off), collect_booking_days 3,
customer_asks_risk 3}.

## Build 19 (Nov 2026): what is new

### The next action: Arka plans, people report (request R72, solution sections 23 and 24)

Migration `20261129120000_build19_next_action.sql`. With `crm.follow_ups.on` off everything is as in Build 18.

- `lead_log` (Build 18's is `private.lead_log_b18`, wrapped): a call from the call log shorter than
  `crm.calls.min_talk_seconds` (20) cannot be `talked` (`too_short`; a short `call_back` is kept but is not a talk);
  an office visit is a talk only when the person was checked in at the office that day (`private.at_office`; the line
  gets `detail.checked_in`); a typed site visit is not a talk (`detail.typed`); Not now and Lost need a talk Arka saw
  in the last 7 days (`private.spoke_proven_since`: a call-log call long enough, a met visit, an office visit while
  checked in) unless the plan proposes the close without what was typed (`talk_first`); the next action's type is the
  plan's (`lead_next_proposal`), or after a talk a call, an office meeting, the quote or Collect the booking; anything
  else needs `leads.all` (`plan_decides`); a next action replacing an open follow-up without an outcome Arka saw (a
  note, our WhatsApp) keeps the old due day (`due_first`), counts as a move by us (a `next_action` line, kind `mine`,
  reason Replaced), once (`moved_already`), to the next working day at most (`too_far`).
- `private.spoke_since` (the customer's day): a Connected or call-back call (typed too), a visit or survey line with
  result `met` (the visit flow), an office visit with `checked_in`, the customer's WhatsApp, a call record of at
  least the minimum talk time. `lead_close`, `lead_mark_later` and `lead_mark_lost` use `spoke_proven_since`.
- `lead_hand_back`: Take it (the lead is given to the telecaller, else the first watcher of the sales team, else the
  CEO, never the caller; the caller's follow-ups, Collect the booking and office meetings on it close; a call for her
  due in 10 minutes of office time with the reason) or Try once (his follow-ups close; a help request asking
  `try_once`; her `help_close` gives him his next step). A `help` line with `detail.hand_back`. `help_requests.asks`
  takes `try_once`.
- The rescue help requests of Build 18 close (`Replaced by Late with the team`). `private.follow_ups_rescue()` runs
  once a day (10:13 am IST, Monday to Saturday, `arka-follow-ups-rescue`): the follow-ups that turned 2 working days
  late in the last 2 days get `rescued_at`; one notice to each owner and one to each watcher ("Late with the team");
  no help requests. Needs attention: `attempt_overdue` carries `detail.take_back` once a follow-up is 2 working days
  late.
- `scorecard` gains `handed_back` at the end; `visits` counts the visit flow only (result `met`); `typed` counts typed
  site visits and office visits without a check-in too.
- The CEO's staff name is `Shravan` (was `Shravan (CEO)`); the role stays on People.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `lead_hand_back(p_lead uuid, p_reason text, p_how text = 'take', p_note text = null)` | leads | the lead's owner, or who holds its open follow-up | `p_reason`: `cant_reach`, `wants_other`, `language`, `too_far`, `too_busy`, `other` (a note is a must: `reason_required`); `p_how`: `take` or `try` (`help_already_open`) |
| `scorecard(p_from date = null, p_to date = null)` | table (as Build 18, then handed_back) | as before | Above |

## Build 20 (Dec 2026): what is new

### The office pin (request R73, note 101)

Migration `20261201100000_build20_office_pin.sql` sets `settings.attendance.office` to the pin Bharat read in the
office on 1 Dec 2026: `lat` 27.198554, `lng` 77.933763, `radius_m` 100, `name` "Office, Shastripuram". A check-in or
check-out within 100 m reads "Office, Shastripuram"; farther, "Away, ... km from the office". 100 m and not 50: a
phone indoors often reads 20 to 50 m off. Settings changes it as before (`office_set`).

### Remove or withdraw an option of the quote file (request R73, note 106)

Migration `20261201110000_build20_remove_option.sql`. `requirement_lines` gains `removed_at`, `removed_by`,
`removed_reason`; a removed option is `active = false` and its letter is never given again.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `quote_option_remove(p_line uuid, p_reason text = null)` | jsonb {line, letter, how} | those working the lead (`private.lead_for_work`) | Never sent (`how` `removed`): the option leaves the file and its unsent draft is deleted. Sent (`how` `withdrawn`): `p_reason` is a must (`reason_required`), the sent quote closes as `lost` with the note "Withdrawn: reason", and the option leaves the file. A booked option cannot go (`quote_booked`). An open quote request for it is called off with its tasks. One timeline line says what went, by whom and why |

### The lead code (request R89, note 151)

Migration `20261202100000_build20_lead_code.sql`. `leads.code` (not null, unique): two letters and a running number,
AG1042. The letters come from `settings.crm.lead_code_letters` (default `AG`, up to 3 letters; anything that is not a
letter is dropped); the number is one series for every lead (`private.lead_code_seq`), so the number alone is unique
too (`leads_code_number_key`). The trigger `leads_code` gives the code when a lead is made and keeps it if anything
tries to change it. The leads there were on 2 Dec 2026 took AG1001 on, in the order they came. `lead_list` gains
`code`. The app finds a lead by its code with or without the letters.

`settings.crm` also gains the numbers of section 25 (docs/leads-visits-quotes.md): `visit_feedback` {on true,
due_before `16:00`, next_day_by `13:00`, tries 3, try_days 2, concern_days 2} and `cover` {per_day 3, asked_open 2}.

### After the visit: the feedback call, cover calls, Give up the lead (section 25, request R87)

Migration `20261202110000_build20_after_visit.sql`. Task kind `visit_feedback`; timeline kind `feedback`.

**`visit_feedback`** (one per visit): `id`, `booking_id` (unique), `lead_id`, `executive_id`, `caller_id`, `task_id`,
`made_at`, `due_at`, `tries`, `result` (`went_well`, `concern`, `did_not_happen`, `not_reached`, `booked`, `closed`),
`concern` (`price`, `trust`, `money`, `family`, `technical`, `other`), `note`, `call_id`, `done_by`, `done_at`,
`concern_closed_at`, `decision` (`happened`, `not_happened`), `decided_by`, `decided_at`. Read by those who see the lead,
except a visit the customer says did not happen: only the caller, the CEO (`leads.all`) and View everything see it until
the CEO decides. In the live feed.

- Made by the trigger `survey_bookings_feedback` when `meeting_ended_at` is set (End the meeting, or the 8:30 pm
  close), for an open lead, with a `visit_feedback` task for the office caller (`private.office_caller`: the lead's
  telecaller, else the one who takes new leads, else whoever watches the sales team, else the CEO; never the
  executive). Due at the office's close the same working day when the meeting ended before `crm.visit_feedback.due_before`
  (16:00), else at `next_day_by` (13:00) the next working day. The lead won (or closed) closes it (`booked`, `closed`).
- A Connected call on the lead after the feedback closes its concern (`concern_closed_at`).

**`tasks`** gains the cover's `cover_kind` (`leave`, `late`, `asked`), `cover_at`, `cover_by` (who asked) and
`cover_reason` (`at_site`, `no_pickup`, `asked_office`). A covered follow-up is on the coverer's My Day
(`my_day.cover_for`); her logged call closes it, and the next action goes back to the owner (`next_step_owner`).

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `visit_feedback_record(p_feedback uuid, p_result text, p_concern text = null, p_note text = null, p_call uuid = null)` | visit_feedback | its caller (or coverer), or `leads.all` | `went_well`: one line. `concern` (`p_concern` a must, `concern_required`; `other` needs `p_note`, `note_required`): kept with its note, the executive's next follow-up due by 11:00 the next working day at the latest (or one made), a push to him. `did_not_happen`: no line on the lead, a push to the CEO. `no_answer`: a try, the call again in 2 office hours; after `tries` (3) or `try_days` (2) working days, `not_reached`. `p_call` and its conversation are logged. Once (`feedback_done`) |
| `visit_dispute_decide(p_feedback uuid, p_happened boolean, p_note text = null)` | visit_feedback | `leads.all` | Not happened: one line on the lead, a push to the executive, counted on the scorecard. Once (`decided_already`) |
| `cover_ask(p_task uuid, p_why text, p_until timestamptz)` | tasks | the task's owner, or `leads.all` | One open follow-up on the office caller's day until `p_until` (within 3 working days, `too_far`), with why; 2 open at a time for each executive (`crm.cover.asked_open`, `covers_full`); not one covered already (`covered_already`) |
| `lead_give_up(p_lead uuid, p_reason text, p_note text = null)` | leads | the lead's owner, or who holds its open follow-up | `too_far`, `wants_other`, `long_leave`, `other` (a note, `reason_required`): his tasks on it close, the lead is the office caller's with a call "Give to an executive", the CEO is told |
| `lead_hand_back(...)` | leads | as before | Old phones: `take` is `lead_give_up`; `try` is `cover_ask` on his open follow-up (`covered_already` if it is covered), or the help request of Build 19 when he has none |
| `scorecard(...)` | as before, then `covers_asked`, `covers_late`, `visits_disputed` | as before | `handed_back` counts the leads given up too |

Each working morning `private.follow_ups_rescue` (10:13 am) marks the follow-ups that turned 2 working days late, tells
their owners, and `private.covers_late` puts up to `crm.cover.per_day` (3) of each executive's late follow-ups on the
office caller's day as cover calls till midnight (oldest first, one never covered first), with one notice "Late with the
team" to her; the rest stay on Needs attention. `needs_attention` adds `concern_open` (a concern open `concern_days` (2)
working days; `detail.feedback_id`) and `visit_disputed` (`detail.feedback_id`, `detail.note`), both for `leads.all`
only, and `detail.covered` on `attempt_overdue`. The weekly spot checks pick only typed talks (a call typed in, never a
call from the call log or a visit), still `spot_checks_per_week` (2) for each person.

Migration `20261202120000_build20_feedback_not_next.sql`: the feedback call is never the lead's next action.
`private.lead_next_step` (the lead's `next_step`), `lead_summary` (the Leads list's next action), `lead_more` (its
person), `private.next_action_owner` (who gets a repeat enquiry or a missed call) and `lead_remind` all skip a
`visit_feedback` task. The signatures are unchanged.

### Leave (docs/attendance-leave-and-live.md, section 1; request R89)

Migration `20261202130000_build20_leave.sql`.

**`leaves`**: `id`, `staff_id`, `from_day`, `to_day`, `part` (`full`, `first_half`, `second_half`; a half only for one
day), `reason` (`sick`, `personal`, `family`, `out_of_town`), `note`, `status` (`pending`, `approved`, `declined`,
`cancelled`), `asked_by`, `asked_at`, `decided_by`, `decided_at`, `cancelled_by`, `cancelled_at`. Read by the person, by
those who approve or see everyone's attendance, and by View everything. In the live feed. Setting
`attendance.leave_max_days` (15).

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `leave_ask(p_from date, p_to date, p_reason text, p_part text = 'full', p_note text = null)` | leaves | anyone, for themselves | A request (`pending`), told to those who approve attendance. From today on (`date_in_past`), at most `leave_max_days` days (`leave_too_long`), a half only for one day (`half_one_day`), no other leave on those days (`leave_overlaps`; a first and a second half of one day may stand). Asked for a day that has begun: its cover starts at once |
| `leave_put(p_staff uuid, p_from date, p_to date, p_reason text, p_part text = 'full', p_note text = null)` | leaves | `attendance.approve`, never for themselves | Approved at once; the person is told |
| `leave_decide(p_leave uuid, p_approve boolean)` | leaves | `attendance.approve`, never their own | Once (`leave_not_pending`). Approved: the days already kept are counted again and today's cover starts. Declined: a cover already started stays for the day |
| `leave_cancel(p_leave uuid)` | leaves | the person, or `attendance.approve` | Before it begins: `cancelled`. Once begun: shortened to yesterday (a day taken stays). Today's leave cover ends |
| `leave_visits(p_leave uuid)` | booking_id, lead_id, lead_name, visit_at, status | the person, `attendance.approve`, View everything | The visits booked on those days, to move or give at the approval |
| `leaves_ahead()` | staff_id, from_day, to_day, part | anyone | Approved leaves from today on, up to 30 days ahead, for the On leave tag where a person is picked; never the reason |
| `attendance_month_report(...)` | as before, then `leave_days`, `half_leave_days` | as before | A full day of approved leave is never absent; it runs as the database and keeps its own row rule |

An approved leave: nothing counts late or early on a full day; a first half starts that day's office hours at their
middle (2:30 pm), a second half ends them there (`private.check_in`, `private.check_out`, `private.leave_recount`).
`private.apply_cover`, every 15 minutes: the people on leave today (approved, or asked and not decided) have their calls
due by the end of their leave that day covered from the start of the day (`cover_kind` `leave`), each to the person's
backup in People, else the lead's office caller, else the CEO (`private.leave_coverer`); one notice "Cover calls for
<name>" a day to each who covers. Then, as before, someone tracked with a backup, not on leave, not checked in an hour
after the office opens. A check-in ends only an absence cover (`leave`, or none), never an asked or a late cover call.
`private.office_caller` (now with `p_at`) and `private.lead_telecaller` skip anyone on leave; when everyone who takes new
leads is on leave, a new lead goes to the default telecaller's backup, else the CEO (Anjali's backup is the CEO, R89).

### The simple quote (piece Q, request R90; design/new-look/quote/simple)

Migration `20261202140000_build20_quote.sql`. The PDF is drawn by the app; the database keeps what it reads.

- Settings, Quote Maker: `front` (`a`, the warranty and the price side by side under the table; `c`, the price as the
  table's last line) and `pages` {`short`, `full`}: the pages of each kind in their order, a value of the new kind
  `pages` in `private.setting_check` (one page at least, each once, of the kind's own: short `front`, `steps`; full
  `offer`, `system`, `savings`, `price`, `next`).
- A quote's own `terms` (written by `requirement_save` as before, copied into the quote by `quote_issue`): `segment`
  (`residential`, `commercial`: a commercial site takes no subsidy), `front`, `pages` {kind: [...]}, `contact`
  ({`kind`: `office`} or {`kind`: `person`, `staff_id`}; none: the lead's executive). Its `parts`: `box.make` (one make;
  a quote made before keeps `makes`, printed with "or") and `cable.ac_m`, `cable.dc_m` (the lengths, printed AC then DC,
  else As needed).
- The product list: the ZAM and hot-dip structures belong to the make `JSW`, the default structure make; the hot-dip
  structure's warranty is 15 years for now (R86); earthing rods of 1 m, copper bonded and GI.

### Live location (piece G, requests R88 to R90; docs/attendance-leave-and-live.md, sections 2 and 3)

Migration `20261202150000_build20_live.sql`. Office phones are tracked at any hour (R89); only the CEO sees live
location and what a phone sends after check-out (R88).

- Right `location.live` (team), given to the owner role only; no function counts `view.all` or `attendance.view_all`
  for it. Settings, `attendance`: `trail_minutes` (10, 5 to 60, `settings.edit`) and `live_on` (false; not in the
  spec, changed only by `live_switch`).
- **`device_keys`**: `id`, `staff_id`, `key_hash` (the SHA-256 of a key made on the phone; never readable from the
  app), `made_at`, `used_at`, `revoked_at`, `state` (what the phone said of itself: `location_on`, `always`,
  `battery_ok`, `notices`), `state_at`. One key a phone, moved to whoever signs in there; one key a person. Read by the
  person, attendance, the CEO and View everything (not `key_hash`).
- **`location_points`** (kind `track`, the 10-minute points) gains `speed`, `heading`, `mocked` (Android's flag for a
  made-up position) and `after_hours` (taken outside the check-in: read only with `location.live`); one track point a
  person a moment.
- **`live_positions`**: one row a person, the newest position sent while watched (`at`, `lat`, `lng`, `accuracy_m`,
  `speed`, `heading`, `battery`, `mocked`, `updated_at`); in the live feed; `location.live` only. **`live_watches`**:
  who watched whom (null: every office phone) from when to when; no screen. **`live_wakes`**: the wakes the server
  function `push` sends as data pushes (`why` `live` from his map, `quiet` after 15 quiet minutes); kept a day.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `device_key_register(p_key text)` | uuid | anyone signed in | The phone's key (32 to 200 characters, made on the phone) now signs for you; ends your key on any other phone; a key that signed for someone else moves to you |
| `device_key_drop(p_key text)` | void | the key's person | Ends the key |
| `location_push(p_key text, p_points jsonb = '[]', p_stops jsonb = '[]', p_live jsonb = null, p_state jsonb = null)` | jsonb {`live`, `until`, `step`, `checked_in`, `saved`, `stops`} | the phone's key, no session needed (`anon` may call it; `not_allowed` for a wrong or ended key, `not_tracked`) | The location service's call. Points `{lat, lng, at, acc, speed, heading, battery, mocked}` (at most 300, two days back to five minutes ahead) kept as `track` points, `after_hours` outside the check-in; the newest inside it is Last seen (`staff_location`, at the time it was taken). Stops as `location_sync` takes them, within today's check-in, cut at the check-out (so the last one may come late). `p_live`: the position now, kept only as the live row while he watches. `p_state`: a phone not ready while checked in gives one `phone_not_ready` notice a day to the CEO. A malformed call saves nothing (`invalid_value`, detail `p_points`, `p_points[i]`, `p_stops[i]`, `p_live`, `p_state`) |
| `live_switch(p_on boolean)` | boolean | `location.live` | Live location on or off (in the activity log); off empties the live rows and ends the watches |
| `live_watch(p_staff uuid = null)` | jsonb {`until`, `woken`} | `location.live`, with Live location on (`live_off`) | The map's request, renewed each minute: the person (null: every office phone) is watched two more minutes; a phone without a live position in the last minute gets a wake (one a minute), sent at once |
| `live_unwatch(p_staff uuid = null)` | void | `location.live` | The map closed: the watch ends now |
| `location_latest()` | table (`staff_id`, `name`, `phone`, `at`, `lat`, `lng`, `accuracy_m`, `speed`, `heading`, `battery`, `mocked`, `live`, `after_hours`, `checked_in`, `checked_out_at`, `silent`, `silent_since`, `place_name`, `here_since`, `missing`, `state_at`) | `location.live`, `attendance.view_all`, `view.all` | One pin a tracked person. Attendance: Last seen (inside the check-in, else the check-in). `location.live`: the newest position at any hour, the live one when newer (`live`: in the last two minutes) |
| `location_trail(p_staff uuid, p_day date)` | table (`at`, `lat`, `lng`, `accuracy_m`, `speed`, `battery`, `mocked`, `after_hours`) | your own; others with `location.live`, `attendance.view_all`, `view.all` | The day's points in order, for the dotted path; inside the check-in only without `location.live` |
| `office_phones()` | table (`staff_id`, `name`, `has_key`, `ready`, `missing`, `state_at`, `used_at`) | `location.live`, `attendance.view_all`, `view.all` | Each tracked person's phone: Ready, or what it lacks in words |
| `push_due(p_token, p_limit)` | jsonb {`push`, `wake`} | the push function | As before, with the wakes due (`id`, `staff_id`, `tokens`) |
| `push_done(p_token, p_ids, p_gone, p_wakes uuid[] = '{}')` | jsonb | the push function | As before; marks the wakes sent |

`private.phone_silent_check`, every 10 minutes: first, at any hour, a wake for each tracked phone with a key that has
sent nothing for 15 minutes (one each 15 minutes; `private.wake_quiet`); then, in office hours only, the silent notice
of a checked-in phone, now one a phone a day (R89, decision 4). The nightly `private.trail_prune` also clears the
wakes after a day and the live rows and watches older than the trail.

### SuryaX on the leads (request R94, 7 Dec 2026)

Migration `20261207100000_suryax_roof_plans.sql`. SuryaX is ST Green's roof design app (repository
`shravanships2/suryax`; the Roof Planner until 5.4). From its version 6.0 it logs in with the person's Arka login,
works on Arka's leads and keeps its plans here. The solution: `docs/arka-link-solution.md` of that repository.

**The right.** `suryax.use` ("Use SuryaX", area `team`, scope `person`): switched on a person's page (People, the
person's rights) with `staff_set_right`, by `people.manage`. SuryaX opens only for its holders. The migration gives
it to every active holder of `people.manage`, so the admin can start.

**`roof_plans`**, one row per SuryaX plan. Read by whoever sees the lead (full or watch, `can_see_lead(lead, true)`)
and by View everything; written only by the functions below. In the live feed.

| column | type | notes |
| --- | --- | --- |
| id | text not null | the plan's own id in SuryaX (`plan-...`; letters, digits, `_` and `-`, 4 to 80) |
| lead_id | uuid not null | the lead it belongs to; never changes |
| version | int not null | 1 on the first save, one more on each |
| plan | jsonb not null | the whole plan as SuryaX keeps it, without the map picture; at most 1.5 MB |
| summary | jsonb not null | for lists and the lead page: `kwp`, `panels`, `panel` (make, model, watt in words), `structure` (in words), `sets`, `tilt`, `faces`, `low_mm`, `high_mm`, `fits` (boolean), `overhang` (words or null), `units` (a year, estimate), `score` (sun score, %), `customer`, `executive` |
| title | text | the customer's name as written in the plan |
| app_version | text | the SuryaX version that saved it |
| pdf_link | text | the link of the design PDF in Google Drive, once SuryaX shared it (request R95) |
| pdf_at | timestamptz | when that PDF was shared |
| pdf_file, pdf_version, pdf_by | text, int, uuid | the file's id in Drive, the plan's version it shows, who shared it (request R95) |
| made_by, made_at | uuid, timestamptz not null | the first save |
| updated_by, updated_at | uuid, timestamptz not null | the newest save |

Only the plan is kept in the database, no PDF or video (Shravan, 7 Dec: the space): SuryaX makes the PDF and
the video again from the plan. Since request R95 a shared PDF is kept in Google Drive and its link here.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `suryax_me()` | jsonb | any login | `{staff_id, name, phone, active, use}`: the person for "Prepared by", and whether SuryaX is open to them (`use`); null for a login with no person |
| `suryax_leads(p_query text = null, p_limit int = 40)` | jsonb (array) | `suryax.use` | The leads the person works (full access), open, in Nurture or won: today's visits of the person first (`visit_today`, the earliest first), then by the next action, then the newest. `p_query` finds by the code (with or without the letters), the name, or 3 or more digits of a phone. Each: `id`, `code`, `name`, `phone`, `area`, `address`, `stage`, `status`, `visit_today`, `plans` (how many) |
| `suryax_lead(p_lead uuid)` | jsonb | `suryax.use`, full or watch access | The lead's facts for a plan: `id`, `code`, `name`, `phones`, `address`, `area`, `lat`, `lng`, `floors`, `discom`, `sanctioned_kw`, `phase`, `roof_type`, `stage`, `status`, `works` (full access), `requirement` (the newest active line: `system_kw`, `system_type`, `panel_brand`, `panel_watt`, `panel_count`, `structure_material`, `structure_mounting`, `structure_height`, `line`, `version`, `name`; null when none), `plans` (those on the lead, newest first, with `summary`, `updated_by` as a name) |
| `roof_plan_save(p_id text, p_lead uuid, p_base int, p_plan jsonb, p_summary jsonb = '{}', p_title text = null, p_app text = null)` | jsonb | `suryax.use`, full access | Saves the whole plan. `p_base`: the version the phone started from, 0 for a new plan. A new plan is version 1; a save from the newest version makes the next one. Answers `{id, lead_id, version, updated_at}`. `stale_version` when another save came first (the newest version in the error's detail): nothing is overwritten. `other_lead` when the plan is on another lead |
| `roof_plan_get(p_id text)` | jsonb | `suryax.use`, full or watch access (or View everything) | The whole plan to open it on another phone: `id`, `lead_id`, `code`, `lead_name`, `version`, `plan`, `summary`, `title`, `updated_at`, `updated_by` (a name) |
| `roof_plans_mine(p_limit int = 200)` | jsonb (array) | `suryax.use` | The plans the person made or saved last, and those on the leads they work, newest first, without the plans themselves: `id`, `lead_id`, `code`, `lead_name`, `version`, `title`, `summary`, `updated_at`, `updated_by` |

New error codes: `suryax_off` (the login has no Use SuryaX), `stale_version` (another phone saved the plan first;
the detail holds the newest version), `other_lead` (the plan belongs to another lead), `plan_too_big` (over 1.5 MB).

#### The Project Coordinator, the technical survey in SuryaX, the design PDF (request R95, 7 Dec 2026)

Migration `20261207150000_coordinator_and_roof_design.sql`; functions `drive` and `staff-admin`.

- **The role.** The role with the key `installation_lead` is named **Project Coordinator** (the key stays: the
  Jobs rules use it). Its person is **Rajkumar** (the sample name Saurav is gone). He does the technical surveys
  (the roof plan), leads the installation and its quality, and has `suryax.use`. A technical survey asked from a
  lead (`site_check_ask`) goes to him by default, as before.
- **The surveyor in SuryaX.** Whoever is asked for a technical survey of a lead has `site` access to it
  (`private.lead_access`). With it he picks the lead in SuryaX, reads its facts and saves the roof plan:
  `suryax_leads` lists the leads he works and the leads he surveys, his work of today first (a visit, or a
  survey), then his other open surveys by their time; each lead carries `survey_at` (the open survey asked of
  him, else null). `suryax_lead` answers for any access level, with `works` (he may save a plan: full or site)
  and `survey` (`{id, check_at, what, note, asked_by}` of the open survey asked of him, else null); each plan in
  `plans` carries `pdf_link`, `pdf_at`, `pdf_version`. `roof_plan_save` takes full or site access;
  `roof_plan_get` any level (or View everything), with the PDF fields; `roof_plans_mine` counts site access.
  The table's row security shows a plan to whoever sees the lead at any level.
- **The design PDF.** New columns on `roof_plans`: `pdf_file` (the file's id in Google Drive), `pdf_version`
  (the plan's version the PDF shows), `pdf_by`. `pdf_link` and `pdf_at` are now written. The database keeps
  the link only; the PDF is one file per plan in the folder "Roof designs" of Arka's Drive folder, private to
  the Drive account.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `roof_plan_pdf_ready(p_id text)` | jsonb | `suryax.use`, full or site access | Asked by the `drive` function before an upload: `{id, lead_id, code, name, version, pdf_file}` (the file to replace, or null) |
| `roof_plan_pdf_set(p_id text, p_link text, p_file text = null, p_version int = null)` | jsonb | `suryax.use`, full or site access | Writes the PDF's link on the plan: a `https://drive.google.com/` or `https://docs.google.com/` address only (`invalid_value` otherwise), the file's id, and the version it shows (the newest when not given; never above the plan's). The plan and its version do not change. Returns `{id, lead_id, version, pdf_link, pdf_at, pdf_version}` |

The `drive` function (`supabase/functions/drive`): SuryaX posts the PDF as the body to
`drive?action=roof_pdf&plan=<id>&version=<n>` (`Content-Type: application/pdf`, at most 12 MB); the function asks
`roof_plan_pdf_ready`, uploads (a new file, or new content for the plan's file), then calls `roof_plan_pdf_set`,
and answers `{id, name, link, version}`. Arka reads a PDF with `{action: 'roof_pdf_get', plan}`: the bytes, for
whoever the row security of `roof_plans` shows the plan to. Errors: `secrets_missing` (Drive is not connected:
`docs/ACCOUNTS.md`, section 7), `not_a_pdf`, `too_big`, `no_pdf`, `download_failed`, `link_not_saved`, and the
database's refusals as they are.

- **Passwords.** Nobody changes their own password (Shravan, 7 Dec: "the employees can't change password by
  themselves only shravan ceo can change"). `staff-admin` makes and sets passwords as standing ones
  (`temp_password: false`): the password told to the person stays until whoever holds `people.manage` sets
  another. The apps no longer ask anyone to choose a password; Change password shows only to `people.manage`.

### The design link (request R96, 25 Dec 2026)

Migration `20261225130000_design_links.sql`. SuryaX 6.20 sends the customer a link in place of a file: a page that
draws the roof in 3D, shows the sun, the shade and the units, and takes the approval or a change
(`docs/design-link-solution.md` of the suryax repository). What the page shows and what the customer does with it is
kept here.

**In plain words.** A link belongs to one design of one roof plan (`roof_plans`); the same design keeps its link, a
changed one gets the next number (Design 1, Design 2) and a link of its own, and the old link names the newer one. A
link does not expire; whoever works the lead can switch it off. The code is 10 letters and digits (without 0, 1, I, L,
O), made at random, and is also the design's code on the documents. Only the newest design can be approved; the first
approval stands, and what was approved never changes.

**`design_links`**, one row per link. Read by whoever sees the lead and by View everything; in the live feed.

| column | type | notes |
| --- | --- | --- |
| code | text | the code of the link |
| plan_id, lead_id | text, uuid | the roof plan and its lead |
| rev | int | the design's number of the plan: 1, 2, 3 |
| plan_version | int | the newest version of the plan that has this design |
| mark | text | a fingerprint of the design as it is drawn, made by SuryaX: the same mark, the same design |
| app_version, made_by, made_at | | who made it, when, with which SuryaX |
| sent_at, sent_by | | when it last went to the customer (SuryaX opened his chat with it) |
| off_at, off_by | | switched off |
| opened, first_opened, last_opened | int, timestamptz | sittings of the customer (half an hour without the page ends one; looks by the staff are not counted) |
| seen_at, seconds, parts | | the last sign of an open page, the time it was on a screen, and the seconds of each part of it |
| told_at | timestamptz | when the staff were last told of an opening |
| approved_at, approved_name, approved_how, approved_by | | the approval: by the page (`link`), at the visit on the phone of the team (`visit`), on `paper`, on `whatsapp`; by whom it was written when not by the page |

**`design_pages`**: `code`, `design` (jsonb, at most 900 KB: what the page draws, without phone number and address),
`sign` (the signature as strokes). **`design_visits`**: `code`, `visit` (a number the page makes), first and last time,
seconds; nothing about the person or the phone. **`design_requests`**: `id`, `code`, `lead_id`, `at`, `name`, `text`,
`pin` (the spot shown on the roof, in the plan's mm), `done_at`, `done_by`. All read by whoever sees the lead; written
only by the functions.

| Function | Returns | Who | What it does |
| --- | --- | --- | --- |
| `design_link_make(p_plan text, p_version int, p_design jsonb, p_app text = null)` | a link | `suryax.use`, full or site access | The link of the plan's design. `p_version` must be the plan's version here (`stale_version` with the newest in the detail). The same version or the same `mark` gives the newest link again, with the page drawn from what is sent now (never once approved); else the next design. A new design marks the changes asked for on the ones before it as done |
| `design_links_of(p_plan text)` | array of links | `suryax.use`, whoever sees the lead | Every link of the plan, the newest first, with the signature |
| `design_links_mine(p_limit int = 100)` | array of links | `suryax.use` | The newest link of each plan the person made or works on, what happened last first, with `lead_code` and `lead_name` |
| `design_link_sent(p_code text)` | a link | full or site access | It went to the customer |
| `design_link_off(p_code text, p_off boolean = true)` | a link | full or site access | Switched off, or on again |
| `design_link_approve(p_code text, p_how text, p_name text = null, p_sign jsonb = null)` | a link | full or site access | An approval that did not come by the page: `visit`, `paper`, `whatsapp`. `p_how` null takes such a one back; one given on the page stays (`approved_by_client`) |
| `design_request_done(p_id bigint, p_done boolean = true)` | a link | full or site access | A change asked for is done, or open again |
| `design_page(p_code text, p_visit uuid = null)` | jsonb | **no login** | The design of a code with how its link stands, and one opening counted for the sitting; null for a code nobody has or one switched off |
| `design_page_seen(p_code text, p_visit uuid, p_part text = null, p_seconds int = 0)` | jsonb | **no login** | Every half minute while the page is on a screen: the part and the seconds. Never more than have passed |
| `design_page_approve(p_code text, p_name text, p_sign jsonb = null)` | jsonb | **no login** | The customer approves (`replaced` when a newer design is there) |
| `design_page_request(p_code text, p_text text, p_name text = null, p_pin jsonb = null)` | jsonb | **no login** | A change asked for; at most 20 on a link (`too_many`) |
| `design_host(p_host text)` | text | `settings.edit`, `suryax.use` | The address of the page for the whole team: a host without `https://` ("suryax-design.example.workers.dev"), blank to take it away. Kept in the setting `suryax`, key `design_page`; `suryax_me` hands it to every phone (`design_page`, with `settings`: whether the person may change it) |

A link (jsonb): `{code, plan_id, lead_id, rev, plan_version, mark, made_at, made_by, sent_at, sent_by, off, viewing,
opened, first_opened, last_opened, seen_at, seconds, parts, approved: {at, name, how, by, sign} | null, requests: [{id,
at, name, text, pin, done_at}]}`. The page gets `{code, rev, made_at, now, approved: {at, name, how} | null, newer:
{code, rev, made_at} | null, asked: [{at, text, done}]}`, and `design` from `design_page`.

Notices: `design_opened` (the first opening, and another one once 12 hours are over), `design_approved`,
`design_change`, to whoever made the link and whoever owns the lead (an approval written by one of them only to the
other); they ring (`private.push_kinds`) and open the lead. The lead's log has a line for each step (kind `document`). New error codes: `design_too_big`, `replaced`,
`approved_by_client`, `too_many`.

The nightly erasure of a lost lead (12 months without activity) clears its documents and photos; roof plans (R94) and
design links stay. To be decided before live use.

## Settings: Quote Maker (key `quote`, Build 17)

`numbers` {prefix `STG/Q`, digits 4, next_fy `26-27`, next 101}, `pdf` (`short`, `full`), `front` (`a`, `c`; Build 20),
`pages` {short, full; Build 20}, `earthing` {rod, length_m,
pits}, `payments` {booking, dispatch, after; 100 in all}, `loan` {bank, own; 100 in all}, `subsidy` {central_1kw,
central_2kw, central_3kw, state_1kw, state_2kw}, `generation` {per_kwp_year}, `office_above_kw` (Arka suggests the
office above it), `words` (the PDF's headlines and lines, by key, over the app's defaults), `messages` {new (the first quote to the customer),
revised (a changed quote, Rev 2), again (the same quote once more), option (another option after one went out): the WhatsApp texts with blanks `{name}`, `{size}`, `{type}`, `{quote_no}`, `{pay}`, `{subsidy}`,
`{net}`, `{saves}`, `{valid_until}`, `{staff}`, `{staff_phone}`, `{company}`, `{changes}`}. In `crm` (Settings, Sales):
`quote_due` {own_today 19:00, own_switch 17:00, own_tomorrow 12:00, office_hours 24, urgent_hours [2, 6]}.

## Error codes

| Code | Means |
| --- | --- |
| `issue_open` | an open issue holds the step: resolve it first (Build 15) |
| `issue_not_open` | the issue is resolved or called off |
| `next_check_required` | Still waiting needs the next check day |
| `not_a_check_step` | only a Check step is checked |
| `not_an_outside_task` | the task happens at no place, or at another place than the trip's |
| `trip_not_open` | the trip is done already |
| `stage_unknown` | no such stage (a running job) |
| `quote_not_found` | no such quote on this lead |
| `not_a_lead_document` | the document is on a job, not kept on a lead |
| `not_tracked` | the person's location is not tracked |
| `live_off` | Live location is off in Settings: the map shows the trail only (Build 20) |
| `not_checked_in` | the location trail is kept only while checked in |
| `not_staff` | the login, or the person named, is not an active staff member |
| `not_allowed` | the rights or role do not allow this, on this record |
| `not_found` | no such record (or not on that lead) |
| `invalid_value` | a value outside its list |
| `phone_invalid` | not a 10-digit Indian mobile number |
| `duplicate_phone` | an open or Nurture lead has this number; `details` is its id |
| `lead_closed` | the lead is Lost, Disqualified or Won (and, for a reminder or an enquiry, not open or Nurture) |
| `lead_not_closed` | only a Lost, Disqualified or Nurture lead opens again |
| `reminded_recently` | you reminded about this lead less than an hour ago |
| `call_not_yours` | the call record is another person's |
| `call_logged` | the call (or its conversation) is already logged |
| `backup_self` | a person is not their own backup |
| `owner_keeps_rights` | the owner role keeps Every lead, Every job, All money, People and Settings |
| `next_step_required` | an open lead would be left with no open task, or a help answer has no next step |
| `next_step_in_past` | the next step time has passed |
| `note_required` | a note needs words or a tag |
| `reason_required` | a reason is needed |
| `feedback_done` | the visit feedback is recorded already (Build 20) |
| `concern_required` | a concern needs its kind (Build 20) |
| `decided_already` | the CEO decided this visit already (Build 20) |
| `covered_already` | the follow-up is covered already (Build 20) |
| `covers_full` | 2 cover calls asked are open already (Build 20) |
| `quote_booked` | a booked option cannot be removed or withdrawn: the job stands on it (Build 20) |
| `leave_too_long` | a leave in one request is at most `attendance.leave_max_days` days (Build 20) |
| `half_one_day` | a half day of leave is one day (Build 20) |
| `leave_overlaps` | another leave is asked or approved on those days (Build 20) |
| `leave_not_pending` | the leave is decided, called off or over already (Build 20) |
| `help_already_open` | the lead already has an open help request |
| `help_not_open` | the help request is closed |
| `date_in_past` | the day or time has passed |
| `date_required` | a later date is needed (Later, Couldn't check) |
| `visit_already_booked` | the lead has an open visit: move it instead |
| `visit_not_open` | the visit is done, cancelled or already met |
| `result_required` | the survey needs its result; a call needs its result |
| `not_installer` | the person named for a technical check does not hold `site_checks.do` |
| `what_required` | say what to check |
| `check_not_open` | the technical check is done or cancelled |
| `changes_required` | Feasible with changes says what has to change |
| `discount_over_limit` | the discount is above the role's limit |
| `quote_not_open` | the quote was already sent |
| `lead_or_job_required` | a task belongs to a lead or a job |
| `title_required` | a task needs a title |
| `due_required` | a task needs its due time |
| `task_not_open` | the task is done or cancelled |
| `outcome_required` | a task closes with an outcome |
| `use_its_action` | this task closes through its own action |
| `not_in_queue` | the quote task is not waiting in the office queue |
| `job_not_active` | the job is cancelled |
| `step_not_open` | the step is done or skipped |
| `step_not_now` | the step belongs to another stage |
| `value_required` | the step needs its value (or its photo too) |
| `dcr_number_invalid` | the DCR certificate number is not 16 digits |
| `locked` | the installation upload waits for the customer's agreement approval |
| `capacity_mismatch` | installed kW is outside the tolerance of the applied kW |
| `proof_required` | the step needs its photo |
| `proof_missing` | a required proof field is missing or has too few photos; `details` is the field key, `hint` its label |
| `undo_expired` | the 30 seconds to undo have passed, or there is nothing to undo: reopen instead |
| `undo_blocked` | something else changed on the job since that Done: reopen instead |
| `already_on_job` | the job has that step already |
| `locked_field` | Arka's rules read this proof field: it stays, and is not loosened; `details` is the key |
| `done_by_ledger` | the ledger does this payment milestone when the dues are clear; nobody ticks it |
| `payment_due` | dispatch waits until the dues before dispatch are paid and verified |
| `payment_not_verified` | the before-dispatch payment is not verified yet |
| `loan_not_sanctioned` | the loan has not passed its sanction step |
| `steps_open` | required steps of this stage are still open |
| `last_stage` | Service is the last stage |
| `file_required` | a received document needs its file; the bill photo must be uploaded first |
| `document_missing` | verify or reject a document only once it is received |
| `payment_done` | the step is fully paid |
| `amount_required` | the amount must be more than 0 |
| `receipt_required` | a token or cash needs its receipt photo |
| `cheque_details_required` | a cheque needs its number, bank, date and photo |
| `reference_required` | UPI and bank transfers need the reference |
| `cheque_not_there` | a cheque moves forward only, and not after cleared or bounced |
| `deposit_details_required` | a deposit needs the bank, the date and the slip photo |
| `not_to_verify` | only collected cash, UPI or bank money is verified |
| `not_a_loan_job` | the job has no loan track |
| `loan_done` | the loan track is complete |
| `registration_first` | bank work starts after the portal registration |
| `sanction_details_required` | the sanction needs its amount, the loan account and the bank's check date |
| `bank_payments_open` | both bank payments must be verified first |
| `cancel_already_asked` | a cancel already waits for the owner |
| `cancel_not_asked` | nobody asked to cancel this job |
| `refund_over_paid` | the refund is more than the customer paid |
| `already_reversed` | the receipt was reversed already |
| `refund_over_credit` | the refund is more than the credit on the job |
| `no_refund_due` | no refund waits to be paid |
| `description_required` | a ticket needs a description |
| `ticket_not_open` | the ticket is closed |
| `resolution_required` | a ticket closes with what was done |
| `token_required` | an own-funds job needs a token |
| `price_required` | the price must be more than 0 |
| `bank_amount_required` | a loan job needs the bank amount, up to the price |
| `name_required` | a role or a person needs a name |
| `name_taken` | another role has this name |
| `unknown_right` | a right that is not in the rights list, or not of that kind (a person right on a role, a role right on one person) |
| `owner_keeps_people` | the owner role keeps People and Settings (since Build 14 `role_save` answers `owner_keeps_rights` first) |
| `owner_needed` | someone active must hold the owner role |
| `keep_your_own` | you would lose People yourself |
| `role_required` | a person holds at least one role |
| `name_mismatch` | the name typed does not match the person's name |
| `has_history` | something names this person: archive instead of deleting |
| `handover_required` | the person has open work: say who takes it over |
| `system_role` | the rules need this role; rename it instead |
| `role_in_use` | someone holds this role |
| `role_has_steps` | a step in the recipe uses this role |
| `phone_taken` | the number belongs to someone else in the team |
| `title_required` | a step needs its words |
| `unknown_role` | no role with that key |
| `radius_invalid` | the office radius is outside 50 to 1000 m |
| `unknown_setting` | a setting or a key that Arka does not know; `details` is the key |
| `built_in_step` | Arka's own steps stay; change who does them, their days or make them optional |
| `unknown_answer` | the first call form got an answer Arka does not know; `details` names it (Build 16) |
| `answers_required` | the first call cannot end while a must is open; `details` lists them (Build 16) |
| `unknown_reason` | no such closing reason, or it is retired (Build 16) |
| `trip_open` | the executive is on the way to another visit (Build 16) |
| `not_reached` | tap I have reached first (Build 16) |
| `code_off` | the customer's code is off until the WhatsApp updates number (Build 16) |
| `meeting_started` | the meeting has started already (Build 16) |
| `meeting_not_started` | start the meeting first (Build 16) |
| `requirement_required` | the meeting ends once the requirement is saved (Build 16) |
| `photos_required` | the house front, the roof from two corners and the meter, or the reason the customer did not allow photos (Build 16) |
| `request_open` | the lead already has an open quote request (Build 16) |
| `request_not_open` | the quote request is already made, sent or called off (Build 16) |
| `not_a_maker` | the person does not make quotes (Build 16) |
| `no_quote_desk` | nobody holds the quote desk (Build 16) |
| `outside_india` | the location is outside India (Build 16) |
| `pin_confirmed` | the pin was confirmed at the site; replace it only with a clear yes (Build 16) |
| `wait_not_over` | wait the minutes in Settings before leaving (Build 16) |
| `name_taken` | a make or model of that name is in the list already (Build 17) |
| `name_required` | a make needs its name (Build 17) |
| `label_required` | a model needs its words (Build 17) |
| `quote_incomplete` | the quote is not ready for its PDF; the detail names what is missing (Build 17) |
| `talk_first` | only the customer sets a later day or says not now: a conversation first (Build 18) |
| `nurture_instead` | more than 30 days away: Nurture instead (Build 18) |
| `moved_already` | "my day is full" moves a follow-up once (Build 18) |
| `too_far` | past the next working day (my day is full), or past 3 days (Collect the booking) (Build 18) |
| `try_instead` | not reachable is a try from the phone, not a move (Build 18) |
| `nothing_to_wait_on` | no open quote or technical check on the lead (Build 18) |
| `too_far_back` | a line logged later goes back 24 hours at most (Build 18) |
| `check_done` | the spot check is already recorded (Build 18) |
| `too_short` | a call shorter than the minimum talk time is a try, never Connected (Build 19) |
| `plan_decides` | the plan decides the type of the next step; another type needs `leads.all` (Build 19) |
| `suryax_off` | the login has no Use SuryaX (`suryax.use`): SuryaX stays closed (R94) |
| `stale_version` | the roof plan was saved from another phone first; the error's detail holds the newest version (R94) |
| `other_lead` | the roof plan belongs to another lead (R94) |
| `plan_too_big` | a roof plan over 1.5 MB (R94) |
