# Leads

The Sales CRM screens (Module 1): the Leads list, Add a lead, and the lead page with every action that
moves a lead, from the first call to Won. The rules live in the database
(`supabase/migrations/20261102090000_crm_and_jobs.sql` and the Build 14 migrations, contract in
`supabase/SCHEMA.md` and `docs/build-14.md`); these screens read tables and views and call the public
functions. They never write a table.

## Routes

`leads_routes.dart` exposes `final List<RouteBase> leadsRoutes`, to sit inside the app's ShellRoute:

| Path | Screen |
| --- | --- |
| `/leads` | `LeadsScreen`, the list |
| `/leads/new` | `AddLeadScreen` |
| `/leads/:id` | `LeadScreen`, the lead page; `?call=<call_records id>` opens that call's outcome sheet once |

`new` and `:id` nest under `/leads`, so a lead opened from another module (`context.go('/leads/<id>')`)
goes back to the list. Won offers to open `/jobs/<job id>` (the Jobs module).

## Files

| File | What it does |
| --- | --- |
| `leads_models.dart` | Rows as PostgREST sends them: `LeadRow` (lead_list with the Build 14 columns), `TimelineLine`, `LeadTask` (action, follow-up plan, tries, cover), `VisitBooking`, `SiteCheck`, `RequirementLine`, `QuoteRow` (valid until), `HelpRequest`, `JobLink` (lead_jobs), `CallRecord` (call_records), `NextProposal` (lead_next_proposal), `SurveyFacts` (surveys), `StaffMember` and `StaffDirectory`, `LeadRights`, `CrmSettings` (crm, company, operations, attendance), `LeadPage`; `cleanPhone`, `shortStep` |
| `leads_words.dart` | The words for every key in the glossary's terms, and `LeadWords.glossary` for lines the database wrote |
| `leads_time.dart` | Office time (Asia/Kolkata whatever the device zone): "Today 10:30 am", "2 h late", "Fri 6 Nov", working days; `talkTime`, rupees with Indian grouping |
| `leads_repository.dart` | Every read and every function call, error codes in plain words (`LeadsRepository.explain`), and the providers; the lead page, the list, the team and the settings are live (`watchLive`) |
| `lead_rules.dart` | The lead page's rules without widgets: next action words, what Save sends (`nextPayload`, `nextProblem`, `changePlan`), the activity's folding, where it stands, eligibility, the size from the bill, the win checklist |
| `lead_widgets.dart` | Shared pieces of the older screens: chips, cards, pay way text, the late and status words of a row, pickers, form boxes, the action bar |
| `lead_icons.dart` | The action and activity icon tiles (contract 6.6) |
| `lead_sheets.dart` | The bottom sheet frame, the type grid, choice chips, the time field, toasts, the number to dial when the dialler cannot open, small pickers |
| `leads_screen.dart` | The list (leads-queue) |
| `lead_add_screen.dart` | Add a lead (leads-queue) |
| `lead_screen.dart` | The lead page: phone (header, actions, next action, stage, tabs) and Windows (two columns); opens the outcome sheet when a call ends |
| `lead_page_parts.dart` | The header, the quick actions, the Next action card, the stage card with the stepper and the win checklist |
| `lead_page_activity.dart` | The Activity tab: where it stands, key events by day, the folded tries, the filters |
| `lead_page_tabs.dart` | The Quotes and Visits tabs |
| `lead_page_details.dart` | The Details tab: cards by topic with an Edit sheet each, the bill photo, eligibility, Directions |
| `lead_outcome_sheet.dart` | How did the call go? (the call from the call log, or one logged by hand) |
| `lead_log_sheet.dart` | Log: the type first (call, WhatsApp call, WhatsApp chat, site visit, office visit, note), then its fields |
| `lead_next_sheet.dart` | The Next action sheet: type, when, who, why it moves |
| `lead_whatsapp.dart` | The saved WhatsApp messages filled for the lead, opening WhatsApp, and the whatsapp line |
| `lead_actions.dart` | Opens each action; the More menu; small dialogs (close a task by hand, move a technical check, confirm a visit) |
| `assign_page.dart` | Give to someone else |
| `help_ask_page.dart` | Ask Anjali to help |
| `book_visit_page.dart` | Book or move a visit, or call it off |
| `site_check_page.dart` | Ask for a technical check |
| `requirement_page.dart` | The requirement form |
| `leads_products.dart` | The stand-in product list for the requirement picks (see below) |
| `quote_task_sheet.dart` | Make a quote task |
| `close_lead.dart` | Won (booking amount with the receipt photo, make the job), Nurture, Lost or Disqualified |

## What each screen reads and calls

| Screen | Reads | Calls |
| --- | --- | --- |
| Leads list | `lead_list` by status | none |
| Add a lead | `staff` with roles (owner picker) | `lead_create`; `duplicate_phone` offers the open lead |
| Lead page | `lead_list`, `tasks` (open), `survey_bookings`, `site_checks`, `requirement_lines`, `quotes`, `timeline`, `help_requests`, `lead_helpers`, `surveys`, `lead_jobs(p_lead)`; `settings` (crm, company, operations, attendance); live on those tables | `task_done` (tasks that close by hand), `survey_confirm`, `site_check_move`, `lead_remind` (watch mode), `lead_reopen` |
| Call | `CallTracker.dial`; when it cannot dial, the number with Copy | |
| Outcome sheet | the call (`CallTracker.pending` and `takeFor`, or `call_records` by id), `lead_next_proposal(p_lead, p_result, p_task)` | first, as picked: `survey_book` (booking page) or the Won page; then `lead_log` with `p_kind` `call` or `whatsapp_call`, `p_result`, `p_tags`, `p_details.answers`, `p_next`, `p_task` when it came from a task, `p_call` when the call is known |
| Log sheet | the current next action | `lead_log` (`p_kind` and that kind's details); a changed next action of the same type moves the task with `task_move` |
| Next action sheet | `lead_next_proposal` when the lead has none | the same type: `task_move(p_task, p_at, p_reason, p_owner)`; another type or a close: `lead_log` with `p_next` and `p_task`; a site visit: `survey_book` first |
| WhatsApp | `settings` crm.whatsapp | opens WhatsApp, then `lead_log` (`p_kind` `whatsapp`, `p_details.sent`) |
| Details | the lead page's rows | `lead_update`; the bill photo: upload to `lead-files/<lead id>/bill-<millis>.jpg`, then `lead_set_bill` |
| Give to someone else | `leads` (open leads per owner), `survey_bookings` today | `lead_assign` |
| Ask for help | the lead's calls | `help_ask` |
| Book or move a visit | `survey_bookings` of the day, `settings` crm | `survey_book`, `survey_move`, `survey_cancel`; a new booking offers the documents list on WhatsApp |
| Technical check | `staff` with `site_checks.do` | `site_check_ask` |
| Requirement | the line, the lead's answers for a new line | `requirement_save`; Save and quote then opens the quote task |
| Quote task | | `task_add` (kind `quote`, for me, a person or the office queue) |
| Won | the lead's quotes | receipt photo to `lead-files/<lead id>/booking-receipt-<millis>.jpg`, then `lead_mark_won` with `p_receipt_path`; offers `/jobs/<id>` |
| Nurture, Lost | | `lead_mark_later`, `lead_mark_lost` (`p_not_a_fit` for Disqualified) |

## Rules the screens follow

- Every open lead has exactly one next action (the Next action card). Taking the proposal as it is needs
  no reason; any change asks why it moves, and the reason goes with it (`p_next.reason` or `task_move`).
- The calls loop (contract 3.4): when a call from Arka ends while the lead page is open, the outcome sheet
  opens with the call's facts (`CallTracker.takeFor`); `/leads/<id>?call=<id>` opens it from the call log
  unless the call is already logged. It cannot close without how it went and a next action, or Won, Lost,
  Disqualified or Nurture. A call logged by hand reads Not verified.
- Activity shows key events by day. A day's unanswered tries and calls under the talk line fold into one
  line; a missed call from the customer is never folded. Changes and Show everything show the rest.
- Watch mode (`lead_list.access` = `watch`): read only, with Remind, Help when asked, and Give to someone
  else for `leads.assign`.
- Actions show only to those whose rights allow them (`LeadRights`); the database checks again and its
  error codes become plain words in `LeadsRepository.explain`.
- Glossary: Nurture (not Later), Disqualified (not Not a fit), Connected (not Talked), Tentative (not
  Pencilled in), Lead score (not dots), Next action (not Next step), Booking amount (not Token), one Log
  button. Lines the database wrote are shown through `LeadWords.glossary`.
- Android only things (the dialler, the call log) go through `CallTracker`, which is inert on Windows.

## Not built yet, and why

- The product list for the requirement form is not in the database yet. `leads_products.dart` holds the
  items on the approved designs; anything else is typed and saved as Not in our list.
- Quotes: Re-quote opens a quote task; the Quote Maker comes later.
- Log, WhatsApp chat: it records who wrote and what we sent; a bill photo the customer sent is added on
  Details.
- Closing a help request (`help_close`) is on the helper's My Day.
