# Jobs

Everything after booking: the Jobs list, the job page with its stages and steps, documents, money with
collections and cheques, the loan track, cancelling and service. It runs on the Operations database
(`supabase/SCHEMA.md`). The database decides every rule; these screens show them and call its functions.

## Routes

`jobs_routes.dart` exposes `final List<RouteBase> jobsRoutes`, to sit inside the app's ShellRoute in place of
the Jobs ComingScreen.

| Path | Screen |
| --- | --- |
| `/jobs` | `JobsListScreen` |
| `/jobs/:id` | `JobScreen` (a job id, `jobs.id`) |
| `/jobs/:id/collect/:step` | `CollectScreen` (`:step` is a `payment_steps.id`; a `collection` task on My Day has it as `ref_id`) |

The job page links to `/leads/<lead id>` (the Leads module) for the sales history.

## Files

| File | What it does |
| --- | --- |
| `jobs_models.dart` | The rows: `JobRow` (job_list), `JobStep`, `RecipeStep`, `StageNames`, `StaffInfo`, `OpsSettings`, `StageVisit`, `JobPerson`, `JobDocument`, `PaymentStep`, `Collection`, `Loan`, `Cancellation`, `ServiceTicket`, `TimelineLine`, `JobDetail`. Also `jobStatus` and `waitingStep` (what a job waits for) and `paidInOrder` (the database's money order, for the Collect preview) |
| `jobs_format.dart` | India time (`Ist`, fixed +5:30), rupees with Indian grouping (`inr`), day and time words, the words for stored values, portal-ready file names (`fileFor`) |
| `jobs_repository.dart` | Every read and every function call; the error codes in plain words (`explain`); the providers |
| `job_access.dart` | `JobContext`: one job as the signed-in person sees it, and who may do what (the SCHEMA "Who" column) |
| `jobs_widgets.dart` | Status pills, the stage path, cards, key and value rows, the action dialog frame (`SavingState`, `actionDialog`, `openJobDialog`), fields, file fields, date and time pickers in India time |
| `jobs_list_screen.dart` | The list |
| `job_screen.dart` | The job page: header, Now (the stage and its steps), all stages, people, activity |
| `job_money.dart` | Money: the payment plan, receipts and cheques; the loan track |
| `job_sections.dart` | Documents, service tickets, cancelling |
| `job_sheets.dart` | The dialogs and bottom sheets that call the functions |
| `collect_screen.dart` | Collect a payment |

Tests: `app/test/jobs_test.dart` (rows, money, the status rule, India time, error words).

## What each screen reads and calls

**Jobs list.** Reads `job_list`, the `job_steps` of each job's own stage (one small read per stage, so later
stages never load), the due `payment_steps` (only when `job_list.price` shows, that is with money rights),
`job_step_recipe` (usual days), `staff` with roles, `stage_names`. Calls nothing. Search by name, area,
phone or job number; filters for stage, status, pay way and DISCOM; grouped by stage on a phone, a table
from 860 px wide. Pull to refresh and a refresh icon.

**Job page.** Reads the job's `job_list` row, `job_steps`, `job_stage_history`, `job_people`, `documents`,
`payment_steps`, `collections`, `loans`, `job_cancellations`, `service_tickets`, `timeline` (by `job_id`,
latest 40), and `settings.operations`. Row security leaves out what the person may not see, and those
sections hide.

| Action | Function |
| --- | --- |
| Done (with the value or photo the step needs) | `job_step_done` |
| Not needed on this job | `job_step_skip` |
| Move to the next stage | `job_next_stage` |
| Add a person | `job_add_person` |
| Document received, verified, rejected, or another one added | `document_mark` |
| Set a date, a new date or a promise | `payment_schedule` |
| Verify cash, UPI or bank money | `collection_verify` |
| Cheque received at the office, deposited, cleared, bounced | `cheque_move` |
| Update the loan, and mark its step done | `loan_save` |
| Customer wants to cancel | `job_ask_cancel` |
| Keep the job, or cancel it with the refund | `job_decide_cancel` |
| Refund paid | `job_refund_paid` |
| Open a ticket | `ticket_open` |
| Close a ticket | `ticket_close` |

**Collect a payment.** `payment_collect` with what came in: cash with its receipt photo, a cheque with its
number, bank, date and photo, UPI or a bank transfer with the reference (bank steps take a bank transfer
only), the place on Android, and `p_next_at` for a balance left. `payment_schedule` for Change. It shows the
account after this payment the way the database counts it (`paidInOrder`).

## Who sees which button

`JobContext` follows each function's "Who": a step's Done for its owner or `jobs.all` on the job's own stage
(the final installation approval only for the owner or manager role; the token, scan and verify steps are
done by the database); skip for `jobs.all`; next stage for `jobs.all` or a step owner in the stage; add a
person for `jobs.all` (the installation lead adds installers); documents verified or rejected with
`documents.view` (`loans.files` for the Bank folder); collect for `money.all`, the collector, the job's sales
executive with `money.collect`, or `jobs.loans` on bank steps; cheques cleared or bounced and verifying with
`money.all`; the loan for `jobs.loans`, `jobs.all` or the sales executive; the cancel decision with
`jobs.cancel`; the refund with `money.refund`; closing a ticket for its owner or `jobs.all`. A refusal still
shows the database's reason in plain words, and the dialog stays open.

## What a job waits for (the status words)

From the first required open step of the job's own stage: a Do step is ours, "On track" until its days
from the stage start (the same due time its task has), then "We are N days late"; a Check step is
"Day N, usually 15" until its check date, then "N days over the usual 15"; an Ask step is "Waiting on the
customer". With no required step left it is "Ready for the next stage" ("In service" at Service). The list
sorts by these, what needs action first.

## Files and photos, for now

File columns are text pointers until the Google Drive upload arrives (SCHEMA.md). Each photo or scan field
suggests a portal-ready name, `jobs/STG_2026_045/STG_2026_045_Aadhaar_front.pdf`, to keep the file under in
the job's Drive folder. The in-app camera with the stamp comes with Drive.

## Not built yet

- Taking and uploading photos and scans (Drive), and the job picture.
- Call and WhatsApp buttons (no phone-call package yet: numbers copy), and the customer's page link.
- A note on a job: the database has no function for it yet.
- The board view and Export to Excel on the list; the Money page and Bank desk.
- The dispatch list, serial scanner and installation photo checklist (Module 3).
- Helpers on a step's task may also do the step (the database allows it); the button shows only to the
  step's owner and the office.
