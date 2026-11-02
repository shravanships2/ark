# Jobs

Everything after booking: the Jobs list and board, the job page with its stages and steps, each stage's
page, installation day, collecting a payment, the owner's cancel page, the dispatch list and the serial
scanner, plus documents, money, the loan track, service and the activity. Built on the design system
(`core/ui`, see `UI.md`) to the boards in `design/boards` (Jobs, Board, Job, JobWin, Stage, Installation,
Collect, CancelJob, Dispatch, SerialScanner). It runs on the Operations database (`supabase/SCHEMA.md`):
the database decides every rule; these screens show them and call its functions.

## Routes

`jobs_routes.dart` exposes `final List<RouteBase> jobsRoutes`, the only thing the router imports.

| Path | Screen |
| --- | --- |
| `/jobs` | `JobsListScreen`: the table or, with `?view=board`, the Board view on Windows; the list by stage on the phone |
| `/jobs/:id` | `JobScreen` (a job id, `jobs.id`) |
| `/jobs/:id/stage/:stage` | `StageScreen`: one stage with its steps and the action for the open step |
| `/jobs/:id/installation` | `InstallationScreen`: installation day |
| `/jobs/:id/collect/:step` | `CollectScreen` (`:step` is a `payment_steps.id`; a `collection` task on My Day has it as `ref_id`) |
| `/jobs/:id/cancel` | `CancelScreen`: the owner decides a cancel request |
| `/jobs/:id/dispatch` | `DispatchScreen`: the dispatch list |
| `/jobs/:id/serials` | `SerialsScreen`: the serial scanner (serials typed for now) |

## Files

| File | What it does |
| --- | --- |
| `jobs_models.dart` | The rows (`JobRow`, `JobStep`, `RecipeStep`, `StageNames`, `StaffInfo`, `OpsSettings`, `StageVisit`, `JobPerson`, `JobDocument`, `PaymentStep`, `Collection`, `Loan`, `Cancellation`, `ServiceTicket`, `TimelineLine`, `JobDetail`), the status rule (`jobStatus`, `waitingStep`, `stepDueAt`), `JobListItem`, `paidInOrder`, and the app-side `KitLine`, `DispatchList`, `SerialsState` |
| `jobs_words.dart` | The words of the process, from the rows: what a job waits for (`waitingFor`), the status tag, the board card (`boardTag`, `boardNote`), the money line (`moneyDue`), the one line at the top of a stage (`nowLine`), the stage lines, each step's line and guide (`stepGuide`: what it is, what it needs, the note) |
| `jobs_format.dart` | India time (`Ist`), rupees as ₹1,20,000 (`inr`), day and time words that take the clock, names (`firstName`, `possessive`, `discomShort`, `jobNoWords`), the words for stored values, portal-ready file names (`fileFor`) |
| `jobs_repository.dart` | Every read and function call, the error codes in plain words (`explain`), the providers, `stepDoneAndMoveOn` (the stage closes by itself after the last required step) and `closeStage` (the owner's one action) |
| `job_access.dart` | `JobContext`: one job as the signed-in person sees it, the clock, and who may do what |
| `jobs_widgets.dart` | The pieces the boards draw that `core/ui` lacks, in its style: `JobType`, `JobPhoto`, `JobHeader`, `StepCell`, `StageCell`, `WinStageRow`, `WinStepRow`, `MoneyCell`, `AccountRow`, `InputCell`, `PickCell`, `DateField`, `NumberCircle`, `JobFooter`, `FooterPage`, `SlideToSave`, `RedButton`, `WinCrumb`, `WinNarrow`, the loading and error cells, the pickers, the money and cheque tags |
| `jobs_list_screen.dart` | The list: the Windows table and board, the phone list |
| `job_screen.dart` | The job page, phone and Windows |
| `job_sections.dart` | The page's pieces: the stage now (`StageNow`, `NowCard`, `stepCells`), all stages, money, the loan track, people, documents, service, cancelling, the activity |
| `job_sheets.dart` | The sheets (on `ArkaSheet`) that call the functions, each staying open with the reason when refused |
| `stage_screen.dart`, `installation_screen.dart`, `collect_screen.dart`, `cancel_screen.dart`, `dispatch_screen.dart`, `serials_screen.dart` | The pages above |

Tests: `app/test/jobs_test.dart` (rows, money, the status rule, the words, the dispatch list and the
serials, India time, error words); `app/test/screenshots/jobs_shots_test.dart` with `jobs_fakes.dart`
(the boards' customers and figures) renders jobs_windows, jobs_board_windows, jobs_phone, job_phone,
job_windows, stage_phone, installation_phone, collect_phone, cancel_windows, dispatch_phone and
serials_phone.

## The process, as the owner set it on 1 Nov

- Each step belongs to one person, its owner. Only the owner sees its button (Done, Answer on a Check,
  Open and Scan on dispatch and serials), on the job page, the stage page, installation day, or from My
  Day. Nobody else ticks or skips someone's step.
- The stage closes by itself: `stepDoneAndMoveOn` calls `job_next_stage` after the last required step
  (`steps_open` and `last_stage` are not errors there). "Move to ..." shows only as a fallback when a
  stage is ready and did not move.
- The owner and the manager (`jobs.all` with the owner or manager role) close a stage from the top:
  one button, "Close Registration: tick the 4 steps left", which ticks the remaining required steps in
  order and asks only for what the database needs (the application number, the DCR number, the installed
  kW, the meter number with its photo, the handover sheet). The DISCOM approval date is saved by the
  database as the day it is ticked, so the sheet does not ask for it.
- The stage card leads with one line: what is next and whose it is ("Pankaj: get the agreement stamped
  at Torrent", "Torrent: feasibility, day 9 of 15", "Anil: the one-time code for the agreement"), the
  status tag and how long it has waited; the steps sit under it, done ones with who and when.
- Registration shows the database's titles in its order: register on PM Surya Ghar, agreement made,
  agreement stamped at Torrent or DVVNL, stamped agreement uploaded, feasibility report with the survey
  photos, approve the agreement from the consumer login, last.
- Money shows only when `job_list.price` is present (the database blanks it without money rights).

## What each screen reads and calls

**Jobs list.** Reads `job_list`, the `job_steps` of each job's own stage, `loans` (bank and step) on
loan jobs, `payment_steps` (due and not due, only with money rights), `job_step_recipe`, `staff` with
roles, `stage_names`. Calls nothing. Search by name, area, phone or job number; filters for stage,
DISCOM, pay way, owner and status; the board filters by status. Export to Excel copies the table as
tab-separated rows to paste into a sheet. Pull to refresh on the phone, a refresh icon on Windows.

**Job page.** Reads the job's `job_list` row, `job_steps`, `job_stage_history`, `job_people`,
`documents`, `payment_steps`, `collections`, `loans`, `job_cancellations`, `service_tickets`, `timeline`
(by `job_id`, latest 40) and `settings.operations`. Row security leaves out what the person may not see,
and those sections hide.

| Action | Function |
| --- | --- |
| A step done by its owner (then the stage closes by itself) | `job_step_done`, then `job_next_stage` |
| Close the stage from the top (owner, manager) | `job_step_done` for each step left, then `job_next_stage` |
| Not needed on this job (owner, manager) | `job_step_skip` |
| Add a person | `job_add_person` |
| Document received, verified, rejected, or another one added | `document_mark` |
| Set a date, a new date or a promise | `payment_schedule` |
| Verify cash, UPI or bank money | `collection_verify` |
| Cheque received at the office, deposited, cleared, bounced | `cheque_move` |
| Update the loan, and mark its step done | `loan_save` |
| Customer wants to cancel | `job_ask_cancel` |
| Keep the job, or cancel it with the refund (the cancel page) | `job_decide_cancel` |
| Refund paid | `job_refund_paid` |
| Open a ticket, close a ticket | `ticket_open`, `ticket_close` |

**Collect a payment.** `payment_collect` with what came in: cash with its receipt photo, a cheque with its
number, bank, date and photo, UPI or a bank transfer with the reference (bank steps take a bank transfer
only), the place on Android, and `p_next_at` for a balance left. `payment_schedule` for Change. The
account after this payment is shown the way the database counts it (`paidInOrder`). The Collect button
sits on the customer's steps only; the bank's money is recorded by money.all or jobs.loans, from the
step's sheet. A paid step shows the day it was paid; cheques and cash not yet cleared or verified sit
under "Cheques and cash on their way" on the Money card.

**Dispatch list and serials.** The database has no dispatch or serial tables yet, so the list being
packed and the serials entered live in the app (`dispatchListProvider`, `serialsProvider`, kept while
the app runs). The kit comes from the lead's active `requirement_lines` row when the person may read it
(the installation team cannot: the items then show without counts). Dispatch does the job's `dispatch`
step with the loading photo as proof and the whole list in the note; Finish on the scanner does the
`serials` step with every serial in the note. The scanner checks a serial against the ones on this job
and its shape; checks against other jobs and the stock list wait for the serial table.

## Where it still differs from the boards, and why

- Pronouns: the boards say "her documents" and "His PAN"; the database has no gender, so the words use
  the customer's first name ("Geeta's documents", "Harish's PAN").
- The job page's Now card shows the one line and every step of the stage (the owner's 1 Nov decision),
  so the All stages list does not repeat the steps under the stage now; it opens the stage page.
- "Her page" on the quick actions is "Tracking" (the page code is copied; the link comes with the
  customer page module).
- The cancel page has no "spent on this job" line: expenses are not in the database yet.
- Installation day lists the database's six steps, not the board's seven; the eleven after photos show
  as a reminder on the install step until the in-app camera arrives.
- Photos and scans are file names until the Drive upload arrives (a sheet types the portal-ready name).
- Call and WhatsApp copy the number (no phone-call package yet). A note on a job waits for a function.
- The serial scanner types serials; camera scanning comes later, and the page says so in one line.

## Not in the design system yet, built here in its style

`JobType` (the 26, 24, 22 and 36 px titles, the serial style), `StepCell` and `StageCell`, the Windows
`WinStageRow` and `WinStepRow` (.stg and .row.stp2), `MoneyCell` and `AccountRow` (.kv with a 150 px
label), `InputCell` and `PickCell` (a typed or picked value on the right of a cell), `DateField` (.dtf),
`NumberCircle`, `JobFooter` and `FooterPage` (.ft), `SlideToSave` (.slide), `RedButton` (a red filled
button), `WinCrumb` (the breadcrumb), `WinNarrow` (a phone-shaped page on Windows), a chip with a dot
(the Board's filters), and the camera frame of the scanner.
