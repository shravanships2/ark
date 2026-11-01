# Leads

The Sales CRM screens (Module 1): the Leads list, Add a lead, and the lead page with every action that
moves a lead, from the first call to Won. Sprint 3b. The rules live in the database
(`supabase/migrations/20261102090000_crm_and_jobs.sql`, contract in `supabase/SCHEMA.md`); these screens
read tables and views and call the public functions. They never write a table.

## Routes

`leads_routes.dart` exposes `final List<RouteBase> leadsRoutes`, to sit inside the app's ShellRoute:

| Path | Screen |
| --- | --- |
| `/leads` | `LeadsScreen`, the list |
| `/leads/new` | `AddLeadScreen` |
| `/leads/:id` | `LeadScreen`, the lead page |

`new` and `:id` nest under `/leads`, so a lead opened from another module (`context.go('/leads/<id>')`)
goes back to the list. Won offers to open `/jobs/<job id>` (the Jobs module).

## Files

| File | What it does |
| --- | --- |
| `leads_models.dart` | Rows as PostgREST sends them: `LeadRow` (lead_list), `TimelineLine`, `LeadTask`, `VisitBooking`, `SiteCheck`, `RequirementLine`, `QuoteRow`, `HelpRequest`, `JobLink`, `StaffMember` and `StaffDirectory`, `LeadRights`, `CrmSettings`, `LeadPage`; `cleanPhone` (mirrors `private.clean_phone`), `shortStep` |
| `leads_words.dart` | The words for every key (stages, statuses, pay ways, sources, call results, tags, help asks, what to check, requirement fields, lost reasons) |
| `leads_time.dart` | Office time: moments are shown on the Asia/Kolkata clock whatever the device zone; "Today 10:30 am", "2 h late"; rupees with Indian grouping |
| `leads_repository.dart` | Every read and every function call, error codes in plain words, and the providers |
| `lead_widgets.dart` | Shared pieces: chips, cards, pay way text, the late and status words of a row, pickers, form boxes, the action bar |
| `leads_screen.dart` | The list: search, status, stage and quick filters, owner for those who follow the team; a table on wide windows |
| `lead_add_screen.dart` | Add a lead (Quick add plus what is already known) |
| `lead_screen.dart` | The lead page |
| `lead_actions.dart` | Opens each action; small dialogs (close a task by hand, move a technical check, confirm a visit) |
| `call_outcome_sheet.dart` | How did the call go? |
| `note_sheet.dart` | Add a note |
| `assign_page.dart` | Give to an executive |
| `help_ask_page.dart` | Ask Anjali to help |
| `book_visit_page.dart` | Book or move a visit, or call it off |
| `site_check_page.dart` | Ask for a technical check |
| `requirement_page.dart` | The requirement form |
| `leads_products.dart` | The stand-in product list for the requirement picks (see below) |
| `quote_task_sheet.dart` | Make a quote task |
| `close_lead.dart` | Won (token received, make the job), Later, Lost or Not a fit |

## What each screen reads and calls

| Screen | Reads | Calls |
| --- | --- | --- |
| Leads list | `lead_list` by status (500 newest; search and filters run on the phone) | none |
| Add a lead | `staff` with roles (owner picker) | `lead_create`; `duplicate_phone` offers the open lead |
| Lead page | `lead_list`, `tasks` (open), `survey_bookings`, `site_checks`, `requirement_lines`, `quotes`, `timeline`, `help_requests`, `lead_helpers`, `jobs` | `task_done` (Close, for tasks that close by hand), `survey_confirm`, `site_check_move` |
| Call outcome | the lead page's rows | first, as picked: `survey_book` or `survey_move` (booking page), `help_ask` (help page), `lead_update` (pay way), `task_add` (quote), `lead_mark_later` or `lead_mark_lost`; then `lead_log_call` with `p_task`, and `p_next_at` only for Call again |
| Add a note | | `lead_add_note` |
| Give to an executive | `leads` (open leads per owner), `survey_bookings` today | `lead_assign` |
| Ask for help | the lead's calls | `help_ask` |
| Book or move a visit | `survey_bookings` of the day, `settings` crm (slots, visits per slot) | `survey_book`, `survey_move`, `survey_cancel` |
| Technical check | `staff` with `site_checks.do` | `site_check_ask` |
| Requirement | the line, the lead's answers for a new line | `requirement_save`; Save and quote then opens the quote task |
| Quote task | | `task_add` (kind `quote`, for me, a person or the office queue) |
| Won | the lead's quotes | `lead_mark_won`, then offers `/jobs/<id>` |
| Later, Lost | | `lead_mark_later`, `lead_mark_lost` (`p_not_a_fit` for Not a fit) |

## Rules the screens follow

- The call outcome order (SCHEMA.md, Things to know 1): any next step other than Call again runs before
  `lead_log_call`, which then goes without `p_next_at`. A step that went through is not repeated when
  Save is tapped again after an error. An open lead needs a next step unless another task stays open.
- The call closes the task it came from: the earliest open call task of the person logging it, or the one
  picked in "This call is for".
- Actions show only to those whose rights allow them (`LeadRights`); the database checks again and its
  error codes become plain words in `LeadsRepository.explain`.
- An installer with a technical check sees the lead's address and the check only, as row security allows.

## Not built yet, and why

- Call and WhatsApp buttons: no package opens the dialler or WhatsApp yet; the phone has a copy button.
- The receipt photo at Won: there is no storage for it yet (Drive later), so the receipt number is typed
  and saved as `p_receipt_path`.
- The product list for the requirement form is not in the database yet (Things to know 16).
  `leads_products.dart` holds the items on the approved designs; anything else is typed and saved as Not
  in our list.
- Qualifying questions (`lead_qualify`), editing details (`lead_update` beyond the pay way), closing a
  help request (`help_close`, on the helper's My Day), visit results and the survey (`visit_log`,
  `survey_record`), quotes (`quote_add`, Quote Maker in sprint 3f), the win checklist and ideas for the
  stage (Settings).
