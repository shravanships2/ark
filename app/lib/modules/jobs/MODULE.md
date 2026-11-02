# Jobs

Everything after booking: the Jobs list and board, the job page with its stages and steps, each stage's
page, installation day, collecting a payment, the receipts ledger, the owner's cancel page, the dispatch
list and the serial scanner, plus documents, the loan track, service and the activity. Built on the
design system (`core/ui`, see `UI.md`) to the boards in `design/boards` (Jobs, Board, Job, JobWin, Stage,
Installation, Collect, CancelJob, Dispatch, SerialScanner, and Money for the ledger on Windows). It runs
on the Operations database (`supabase/SCHEMA.md`, and section 4.3 of `docs/build-14.md` for step proof
and the receipts ledger): the database decides every rule; these screens show them and call its
functions.

## Routes

`jobs_routes.dart` exposes `final List<RouteBase> jobsRoutes`, the only thing the router imports.

| Path | Screen |
| --- | --- |
| `/jobs` | `JobsListScreen`: the table or, with `?view=board`, the Board view on Windows; the list by stage on the phone |
| `/jobs/:id` | `JobScreen` (a job id, `jobs.id`) |
| `/jobs/:id/stage/:stage` | `StageScreen`: one stage with its steps and the action for the open step |
| `/jobs/:id/installation` | `InstallationScreen`: installation day |
| `/jobs/:id/collect/:step` | `CollectScreen` (`:step` is a `payment_steps.id`; a `collection` task on My Day has it as `ref_id`) |
| `/jobs/:id/money` | `MoneyScreen`: the receipts ledger |
| `/jobs/:id/receipt` | `ReceiptScreen`: Record a receipt (`?step=<payment step id>&kind=<receipt type>` to start on one) |
| `/jobs/:id/cancel` | `CancelScreen`: the owner decides a cancel request |
| `/jobs/:id/dispatch` | `DispatchScreen`: the dispatch list |
| `/jobs/:id/serials` | `SerialsScreen`: the serial scanner (serials typed for now) |

## Files

| File | What it does |
| --- | --- |
| `jobs_models.dart` | The rows (`JobRow`, `JobStep` with its `proof`, `values` and `undoUntil`, `RecipeStep` with `condition` and `startStage`, `StageNames`, `StaffInfo`, `OpsSettings`, `StageVisit`, `JobPerson`, `JobDocument`, `PaymentStep`, `Collection` with its kind, payer and reversal, `Loan`, `Cancellation`, `ServiceTicket`, `TimelineLine` with its `detail`, `JobMoney`, `CompanyDetails`, `JobDetail`), the proof fields and their checks (`ProofField`, `proofIssue`, `proofWords`), a step's history (`stepHistory`), the status rule (`jobStatus`, `waitingStep`, `stepDueAt`), `JobListItem`, `paidInOrder`, and the app-side `KitLine`, `DispatchList`, `SerialsState` |
| `jobs_words.dart` | The words of the process, from the rows: what a job waits for, the status tag, the board card, the money line, the one line at the top of a stage, the stage lines, each step's line and guide (`stepGuide`), and proof values in words (`proofValueWords`, `proofLines`, `proofSummary`) |
| `jobs_format.dart` | India time (`Ist`), rupees as ₹1,20,000 (`inr`) and in Indian words (`rupeesInWords`: lakh and crore), day and time words that take the clock, names, the words for stored values (modes, receipt types, payers), portal-ready file names (`fileFor`) |
| `jobs_repository.dart` | Every read and function call, the error codes in plain words (`explain`; `proof_missing` names the field from its hint), the live providers, `closesStage` and `moveOnAfter` (the stage closes by itself after its last required step), `closeStage` (the owner's one action) |
| `job_access.dart` | `JobContext`: one job as the signed-in person sees it, the clock, and who may do what (`canDoStep` from the step's start stage, `canReopen` and the testable `mayReopen`, `addableSteps`, the money actions) |
| `job_proof.dart` | Step proof on the device: the photo seam (`JobPhotoStore`: camera on Android, files on Windows, the job-files bucket, signed links), `ProofDraft` (what is being entered), `ProofFields` (the fields of a step, marked Required or Optional), `ProofThumb`, `StoredPhotos` |
| `step_sheets.dart` | Done (`openStepDone`, `StepDoneSheet`: the confirm sheet with the proof), the Undo bar (`showUndoBar`), the step's own sheet with its history (`showStepSheet`), `ReopenSheet`, `AddStepSheet`, the referral ask on WhatsApp (`ReferralCard`) |
| `money_ledger.dart` | The receipts ledger as the database counts it (`Ledger`: where each receipt went, credit, refunds), the dues in the glossary's words (`dueLabel`), where a receipt went in words (`allocationWords`), receipt types, payers and references, money taken or paid back with a minus (`ledgerAmount`, "-₹5,000"), and the customer's money that stands for Collect and Cancel (`standingCustomerMoney`, `customerNet`: reversed pairs drop out, refunds come off) |
| `money_entry.dart` | What money forms share: the amount with Indian grouping, `MoneyPhoto` and `MoneyPhotoCell` (a receipt, cheque, draft or slip photo uploaded under `money/`) |
| `money_sheets.dart` | A receipt's sheet (`showReceiptSheet`) with its PDF, Verify, the cheque's moves and Reverse; `ReverseSheet`, `VariationSheet`, `RefundSheet`; the PDF's facts (`receiptFacts`) |
| `receipt_pdf.dart` | The receipt as a PDF (package `pdf`, Inter for the ₹ sign) and its delivery: shared on Android (`share_plus`), saved in Downloads and opened on Windows |
| `jobs_widgets.dart` | The pieces the boards draw that `core/ui` lacks, in its style: `JobType`, `JobPhoto`, `JobHeader`, `StepCell`, `StageCell`, `WinStageRow`, `WinStepRow`, `MoneyCell`, `AccountRow`, `InputCell`, `PickCell`, `DateField`, `NumberCircle`, `JobFooter`, `FooterPage`, `SlideToSave`, `RedButton`, `WinCrumb`, `WinNarrow`, the loading and error cells, the pickers, the money and cheque tags, `dialOrCopy` and `whatsappOrCopy` |
| `jobs_list_screen.dart` | The list: the Windows table and board, the phone list |
| `job_screen.dart` | The job page, phone and Windows |
| `job_sections.dart` | The page's pieces: the stage now (`StageNow` with the steps of other stages open now, `NowCard`, `stepCells`, `doStep`), all stages, money, the loan track, people, documents, service, cancelling, the activity |
| `job_sheets.dart` | The sheets (on `ArkaSheet`) that call the functions, each staying open with the reason when refused: Not applicable, Close the stage with each step's proof, people, documents, dates, the deposit, the loan, cancelling, service, the job menu |
| `stage_screen.dart`, `installation_screen.dart`, `collect_screen.dart`, `money_screen.dart`, `receipt_screen.dart`, `cancel_screen.dart`, `dispatch_screen.dart`, `serials_screen.dart` | The pages above |

Tests: `app/test/jobs_test.dart` (rows, money, the status rule, the words, the dispatch list and the
serials, India time, error words); `app/test/jobs_money_test.dart` (the proof checks, the amount in
Indian words, the ledger's allocation, who may reopen, the new codes, the receipt PDF);
`app/test/screenshots/jobs_shots_test.dart` with `jobs_fakes.dart` renders jobs_windows,
jobs_board_windows, jobs_phone, job_phone, job_windows, stage_phone, installation_phone, collect_phone,
cancel_windows, dispatch_phone and serials_phone; `jobs_money_shots_test.dart` with
`jobs_money_fakes.dart` (a stand-in for the camera and the bucket) renders step_done_phone,
undo_bar_phone, step_history_phone, money_phone, money_windows, receipt_phone, job_correction_phone and
add_step_phone.

## The process, as the owner set it on 1 Nov and the testing notes of 2 Nov

- Each step belongs to one person, its owner. Only the owner sees its button (Done, Answer on a Check,
  Open and Scan on dispatch and serials), on the job page, the stage page, installation day, or from My
  Day. Nobody else ticks someone's step; the owner and the manager mark one Not applicable, with a
  reason.
- **Done asks for the step's proof (notes 17, 18).** The confirm sheet shows the step's proof fields
  from `job_steps.proof`, in order: photos with their count, a number with its unit, a text with its
  shape ("16 digits"), a date, a choice, yes or no; each says Required until it is given, or Optional;
  any step takes more photos. Photos are taken on Android or chosen from files on Windows, shrunk on the
  device and uploaded to `job-files/<job id>/steps/<step id>/` as stored photos (path, time, place).
  Nothing is saved until every required field is in, and the sheet names what is missing in one line
  ("Needs the receipt photo and the date paid."); `job_step_done` gets `p_values`, and its own
  `proof_missing` reads the same way from the field's label.
- **Undo.** After Done a bar shows for 10 seconds with Undo (`job_step_undo`, which the database allows
  for 30). When the step was the stage's last required one, the stage closes when the bar goes
  (`job_next_stage`), so an Undo never meets a stage that already moved. Too late or something changed
  since: the bar says to reopen the step with a reason instead.
- **Reopen.** The person who did a step reopens it with a reason while the job is in that stage and no
  other step of the stage was done after it; anyone with `jobs.reopen` reopens any step at any stage
  (`job_step_reopen`). Its values stay in its history and its owner gets the task again; a reopened step
  of a stage already passed shows on the stage now and can be done again. The steps the database does
  itself (the booking amount, the documents, the payment milestones) are not reopened.
- **History.** A tap on any step opens its sheet: where it stands, what was given (values and photos),
  and every done, reopen, add and Not applicable from its `step` timeline lines, with who, when and the
  reason.
- **The DISCOM corrections (note 15).** Name correction and Load enhancement live in DISCOM approval but
  can be done from booking (`start_stage`): they show on the stage now with "From 3 DISCOM approval" and
  their owner's Done. Arka adds them at Won when the bill is in another name or the load is short; Add a
  step (the job menu, and the DISCOM approval page) adds one by hand with a reason (`job_step_add`).
- The stage closes by itself after its last required step. "Move to ..." shows only as a fallback when a
  stage is ready and did not move.
- The owner and the manager (`jobs.all` with the owner or manager role) close a stage from the top: one
  button, "Close Registration: tick the 4 steps left", which ticks the remaining required steps in order
  and asks for the proof each one requires. Not while a payment milestone of the stage is open.
- The stage card leads with one line: what is next and whose it is, the status tag and how long it has
  waited; the steps sit under it, done ones with who and when.
- **Payment milestones clear themselves.** 50% before dispatch, the margin money and the last 15% are
  done by the database as soon as their dues are paid from the receipts; nobody ticks them, and their
  stage card points to the Money page. Dispatch waits for the dues before dispatch (`payment_due`), and
  the dispatch list says how much is still due.
- The referral step (Ask for referrals, Solar ON) opens WhatsApp with Settings' `referral_ask` text
  filled in (`core/contact.dart`); without WhatsApp the number and the text are there to copy.
- Words follow the glossary: Not applicable, with a reason; Optional; Snags; Booking amount; Margin
  money; Loan disbursement 1 and 2.
- Money shows only when the person sees the job's money (`job_list.price`, `payment_steps`, `job_money`).

## What each screen reads and calls

Every job provider is live (`core/data/live.dart`): the list on `jobs`, `job_steps`, `payment_steps`,
`collections` and `loans`; a job page on `jobs`, `job_steps`, `payment_steps`, `collections`,
`documents`, `loans`, `tasks` and `timeline` for that job; the step history on `timeline` and
`job_steps`; the team on `staff` and `staff_roles`; Settings on `settings` by key.

**Jobs list.** Reads `job_list`, the `job_steps` of each job's own stage, `loans` (bank and step) on
loan jobs, `payment_steps` (due and not due, only with money rights), `job_step_recipe`, `staff` with
roles, `stage_names`. Calls nothing.

**Job page.** Reads the job's `job_list` row, `job_steps` (with `proof`, `values`, `undo_until`),
`job_stage_history`, `job_people`, `documents`, `payment_steps`, `collections`, `loans`,
`job_cancellations`, `service_tickets`, `timeline` (by `job_id`, latest 40, with `detail`), `job_money`,
`settings.operations`; a step's sheet reads the job's `step` lines; receipts read `settings.company`.
Row security leaves out what the person may not see, and those sections hide.

| Action | Function |
| --- | --- |
| A step done by its owner, with its proof (then the stage closes by itself after the Undo bar) | `job_step_done` (`p_values`), then `job_next_stage` |
| Undo, within the bar | `job_step_undo` |
| Reopen, with a reason | `job_step_reopen` |
| Add a step (Name correction, Load enhancement) | `job_step_add` |
| Close the stage from the top (owner, manager) | `job_step_done` for each step left, then `job_next_stage` |
| Not applicable, with a reason (owner, manager) | `job_step_skip` |
| Add a person | `job_add_person` |
| Document received, verified, rejected, or another one added | `document_mark` |
| Set a date, a new date or a promise | `payment_schedule` |
| Record a receipt (and Collect on a due) | `receipt_record` |
| Reverse a receipt, with a reason | `receipt_reverse` |
| Add a variation | `payment_variation_add` |
| Refund credit | `receipt_refund` |
| Verify cash, UPI or bank money | `collection_verify` |
| Cheque or draft received at the office, deposited (with the slip photo), cleared, bounced | `cheque_move` |
| Update the loan, and mark its step done | `loan_save` |
| Customer wants to cancel | `job_ask_cancel` |
| Keep the job, or cancel it with the refund (the cancel page) | `job_decide_cancel` |
| Refund paid | `job_refund_paid` |
| Open a ticket, close a ticket | `ticket_open`, `ticket_close` |

**Collect a payment.** A receipt for one due (`receipt_record` with the due's type and `p_step`): cash
with its receipt photo, a cheque or demand draft with its number, bank, date and photo, UPI or a bank
transfer with the reference (the bank pays by transfer only), the place on Android. Less than agreed
keeps its new date with `payment_schedule`. The photos go to `job-files/<job id>/money/`.

**Money (the receipts ledger, note 13).** The totals from `job_money` (planned, received, due now,
credit, refunded, the bank's share), the payment schedule from `payment_steps` with what each due has,
the payment milestones on the job, and every receipt from `collections`: its type, payer, mode,
reference, photo, who received it and where it went. Where it went is worked out the database's way:
per payer side, a receipt clears its own due first, then the oldest open dues in order; reversed
receipts and cheques or drafts not cleared do not count; the rest is credit. Each receipt has a PDF with
the company's details from `settings.company` (only what is set), the receipt number and date, the payer,
the amount in figures and in Indian words, the type, mode, reference, job, customer and who received it.

**Dispatch list and serials.** The database has no dispatch or serial tables yet, so the list being
packed and the serials entered live in the app (`dispatchListProvider`, `serialsProvider`, kept while
the app runs). The loading photo and the photo of the labels are uploaded under their steps; Dispatch
and Finish open the step's confirm sheet with the photo in and the list or the serials as its note.

## Where it still differs from the boards, and why

- There are no boards for the confirm sheet, the Undo bar, a step's history, the money page and Record a
  receipt: they are built in the look of the Job, Stage, Collect and Money boards.
- Pronouns: the boards say "her documents" and "His PAN"; the database has no gender, so the words use
  the customer's first name ("Geeta's documents", "Harish's PAN").
- The job page's Now card shows the one line and every step of the stage (the owner's 1 Nov decision),
  so the All stages list does not repeat the steps under the stage now; it opens the stage page.
- "Her page" on the quick actions is "Tracking" (the page code is copied; the link comes with the
  customer page module). Call opens the dialer and WhatsApp the chat; where they cannot open, the number
  is copied.
- The cancel page has no "spent on this job" line: expenses are not in the database yet.
- Installation day lists the database's steps; the after photos are asked for by the install step's
  proof.
- Document scans are still file names until the Drive upload arrives (a sheet types the portal-ready
  name); step and money photos are uploaded.
- A note on a job waits for a function.
- The serial scanner types serials; camera scanning comes later, and the page says so in one line.

## Not in the design system yet, built here in its style

`JobType` (the 26, 24, 22 and 36 px titles, the serial style), `StepCell` and `StageCell`, the Windows
`WinStageRow` and `WinStepRow` (.stg and .row.stp2), `MoneyCell` and `AccountRow` (.kv with a 150 px
label), `InputCell` and `PickCell`, `DateField` (.dtf), `NumberCircle`, `JobFooter` and `FooterPage`
(.ft), `SlideToSave` (.slide), `RedButton`, `WinCrumb`, `WinNarrow`, a chip with a dot (the Board's
filters), the camera frame of the scanner, the photo thumbnail (`ProofThumb`, 72 px round 12), and the
Undo bar's content (the theme's snack bar with the seconds and a gold bar running out).
