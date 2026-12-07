# Leads

The Sales CRM screens (Module 1): the Leads list, Add a lead, and the lead page with every action that
moves a lead, from the first call to Won, and Needs attention with its Leads and Jobs sides. The rules
live in the database (`supabase/migrations/20261102090000_crm_and_jobs.sql`, the Build 14 migrations and
`20261114110000_leads_and_quotes.sql`; contract in `supabase/SCHEMA.md`, `docs/build-14.md` and
`docs/build-15.md`); these screens read tables and views and call the public functions. They never write
a table.

## Routes

`leads_routes.dart` exposes `final List<RouteBase> leadsRoutes`, to sit inside the app's ShellRoute:

| Path | Screen |
| --- | --- |
| `/leads` | `LeadsScreen`, the list |
| `/leads/new` | `AddLeadScreen` |
| `/leads/attention` | `NeedsAttentionScreen`; `?side=jobs` opens its Jobs side |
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
| `quote_make_page.dart` | Make the quote (note 32): the requirement (from the survey, or the line), the quote with its file, send; Revise the quote with `p_replaces` |
| `lead_quote_files.dart` | A quote's file in `lead-files/<lead id>/quotes/`: attach (`quote_attach`), open, share on WhatsApp (the share sheet on a phone; saved and opened, with the chat, on a PC) |
| `survey_page.dart` | Record the survey: six groups of photos into `lead-files/<lead id>/survey/`, how it went, who makes the quote (`survey_record`); the survey photos sheet |
| `lead_documents.dart` | Documents before booking (note 36) on Details: the ones the customer offered (`lead_document_add`, `lead_document_remove`) |
| `lead_status_card.dart` | The won lead's status card (`lead_job_status`) with the owner's call button and Pass a message (`job_message`) |
| `needs_attention_screen.dart` | Needs attention in two sides (note 43): Leads (`needs_attention`) and Jobs (`job_attention`) |
| `lead_close_sheet.dart` | Build 16 (D3): Close the lead with a reason: the group, its reason, only the facts it asks, the line saying how it closes; `lead_close`, with the installers named before as picks (`close_installers`) |
| `lead_first_call.dart` | Build 16 (D2): the first call form inside the call sheet at a lead's first Connected call: the need, the home, the money with the loan pre-check, the decision; saved as she types (`lead_first_call`), two columns on a wide screen |
| `lead_progress.dart` | Build 16 (E1): Progress in place of the stage line (Contact, Site visit, the technical survey when asked, Quote, Booking, each with its own state), read from the lead page's facts as `lead_progress` does; the ring of 4 parts around the initials (`LeadRing`, `ringOf`) |
| `lead_visit_steps.dart` | Build 16 (F1): on the day of the visit, the lead page's first card takes the executive through the steps (confirm, Start the trip, I have reached, the meeting with a photo while the code is off, the end) and the exceptions (no answer, go anyway, another time, not reachable, running late, cannot go, the customer not here with the wait) |
| `lead_rating.dart` | Build 16 (D1): the rating's words and pictures (flame, sun, snow), `LeadScoreMark` where the lead score used to be (the dots on a database from before Build 16), and the "Why Hot" card with the reasons, the last talk, the risks and what is still to ask |

## What each screen reads and calls

| Screen | Reads | Calls |
| --- | --- | --- |
| Leads list | `lead_list` by status | none |
| Add a lead | `staff` with roles (owner picker) | `lead_create`; `duplicate_phone` offers the open lead |
| Lead page | `lead_list`, `tasks` (open), `survey_bookings`, `site_checks`, `requirement_lines`, `quotes`, `timeline`, `help_requests`, `lead_helpers`, `surveys`, `lead_jobs(p_lead)`; `settings` (crm, company, operations, attendance); live on those tables | `task_done` (tasks that close by hand), `survey_confirm`, `site_check_move`, `lead_remind` (watch mode), `lead_reopen` |
| Call | `CallTracker.dial`; when it cannot dial, the number with Copy | |
| Outcome sheet | the call (`CallTracker.pending` and `takeFor`, or `call_records` by id), `lead_next_proposal(p_lead, p_result, p_task, p_said)` | first, as picked: `survey_book` (booking page) or the Won page; then `lead_log` with `p_kind` `call` or `whatsapp_call`, `p_result`, `p_tags`, `p_details.said` and `p_details.answers`, `p_next`, `p_task` when it came from a task, `p_call` when the call is known |
| Log sheet | the current next action | `lead_log` (`p_kind` and that kind's details); a changed next action of the same type moves the task with `task_move` |
| Next action sheet | `lead_next_proposal` when the lead has none | the same type: `task_move(p_task, p_at, p_reason, p_owner)`; another type or a close: `lead_log` with `p_next` and `p_task`; a site visit: `survey_book` first |
| WhatsApp | `settings` crm.whatsapp | opens WhatsApp, then `lead_log` (`p_kind` `whatsapp`, `p_details.sent`) |
| Details | the lead page's rows, `documents` of the lead | `lead_update` (with `landmark` and `best_time`); the bill photo: upload to `lead-files/<lead id>/bill-<millis>.jpg`, then `lead_set_bill`; a document offered: upload to `lead-files/<lead id>/documents/<kind>-<millis>.jpg`, then `lead_document_add`; `lead_document_remove` |
| Quotes tab | the lead page's quotes (number, option, revision, state, changes, before check, file) | Open (a signed link), Share, Attach (upload to `lead-files/<lead id>/quotes/`, then `quote_attach`) |
| Make the quote | the lead page, live | `requirement_save` (the line from the survey), `quote_add` (`status` `not_sent`, `p_line`, `p_option`, `p_replaces`), `quote_attach`, `quote_mark_sent` |
| Survey | | photos to `lead-files/<lead id>/survey/<group>-<millis>.jpg`, then `survey_record` with their paths in `p_data.photos` by group |
| Status card | `lead_job_status(p_lead)` | `job_message(p_job, p_text)` |
| Needs attention | `needs_attention()`; `job_attention()` for Every job, View everything or Give tasks and plan trips | none |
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
- View everything (`view.all`, `lead_list.access` = `view`, the Founder): every leads screen shows, with
  no button that changes anything (not Remind, not Share, not Pass a message); Open and the number stay.
- What the customer said (note 24; eight picks since Build 18): after Connected, one pick first (Ready to
  book, Wants a visit, Wants a quote or a new price, Thinking it over, Waiting on family or money, Comparing
  other installers, Call me on a day, Not interested); the plan's proposal comes with `p_said`, and the lower
  part is Next follow-up. Ready to book, Call me on a day and Thinking it over (when the plan does not know
  the day) ask for the day (`saidNeedsDay`). The header names what is still to ask (`lead_list.missing`, the bill once); the card names
  whose late work it is and how late ("Aryan, 2 days late"), or Waiting on customer when the calls go
  unanswered; an open technical check is its own Waiting on line, the stepper gets a wrench on Survey done.
- Before booking only the bill is asked (note 36): a new visit offers the bill ask, not the documents list;
  Aadhaar, PAN and the passbook go on Details only when the customer offers them.
- Actions show only to those whose rights allow them (`LeadRights`); the database checks again and its
  error codes become plain words in `LeadsRepository.explain`.
- Glossary: Nurture (not Later), Disqualified (not Not a fit), Connected (not Talked), Tentative (not
  Pencilled in), Hot, Warm, Cold (the rating; Lead score only on a database from before Build 16), Next
  action (not Next step), Booking amount (not Token), one Log
  button. Lines the database wrote are shown through `LeadWords.glossary`.
- Android only things (the dialler, the call log) go through `CallTracker`, which is inert on Windows.
- Progress (Build 16, E1; solution section 3): once lead_list sends `visit_state`, the stage card shows
  Progress, one line per fact; a quote sent before the visit says "before the visit" and the visit keeps
  its own answer. The header and the queue rows draw the ring of 4 parts (Contact, Site visit, Quote,
  Booking). A row whose quote went first says "quote sent, visit not done". The executive's visit is a
  site visit in every word (Visit booked, Visit done, Assign the visit); Survey means the technical survey.
- Closing a lead (Build 16, D3; solution section 13): Lost and Nurture open Close the lead (Nurture on
  Timing) when the database has the reasons (`settings.crm.close_reasons`); before Build 16 the old sheets.
  The reason decides Lost, Nurture until a day, or Disqualified; it asks only its facts; Other is typed and
  picks how it closes. When the loan pre-check said the loan will not work, Papers missing for a loan comes
  filled. The call sheet's own closes still send the reason in words; the database counts it when it
  matches a label.
- The first call form (Build 16, D2; solution section 12): at the first Connected call of an open lead
  (`lead_list.first_call_at` empty) the call sheet shows the form above "What she said". What the lead came
  with is filled in; each tap is saved at once (`lead_first_call` with no ending); the bill suggests the
  size (about 1 kW for every ₹1,000 a month); three phase only from 5 kW; Bank loan opens the pre-check and
  Arka's result in words. Save checks the musts (the bill, own house, how they pay, when they decide; not
  for an ending that closes the lead) and ends the call through `lead_first_call` with its ending. After that
  call the form does not come back; later calls ask only what is missing.
- The rating (Build 16, D1; solution section 2): the database works it out (`leads.rating`, `rating_why`,
  `last_talk_at`); nobody types it. Every Leads screen shows its word with its picture beside the name: the
  queue rows, the Windows table, the Pipeline cards, the lead page header, Ask to help and the technical
  check. A lead nobody has talked to shows nothing ("No talk yet" on its page); Not a fit is a quiet tag.
  The lead page has "Why Hot" (or Warm, Cold) under the stage card. Leads gets a Hot queue after New (first
  for an executive). Inside one day of a queue Hot comes first, Warm second, Cold last (`compareQueue`), a new
  lead waiting for its first call with the Hot ones; late still comes first, and visits, the rest of today
  and Nurture keep to the clock. Needs attention has Hot leads not touched (`hot_quiet`). The numbers are in
  Settings, Sales, Lead rating. The follow-up days after a quote by rating come with Step 2 (quotes).

## Not built yet, and why

- The product list for the requirement form is not in the database yet. `leads_products.dart` holds the
  items on the approved designs; anything else is typed and saved as Not in our list.
- Quotes: the Quote Maker comes later (note 35). A quote's file is a photo for now (the camera on a phone,
  a picture file on a PC): choosing a PDF needs a file picker package (`file_selector`) in `pubspec.yaml`;
  `pickQuoteFile` in `lead_quote_files.dart` is the one place to add it.
- The survey page records the photos and "How did it go?"; the measurements, connection and access steps
  of the SiteSurvey board come later.
- Log, WhatsApp chat: it records who wrote and what we sent; a bill photo the customer sent is added on
  Details.
- Closing a help request (`help_close`) is on the helper's My Day.

## Build 16, F1 the rest: the visit across the day

- `visit_moves.dart`: the moves that need the phone (Start the trip, I have reached, the meeting's start with a
  photo), shared by the lead page's visit card, the visit bar and the visit row in My Day; `leaveBy` (the
  road at 25 km an hour from the office pin, 10 minutes in hand) and `spanWords`.
- `visit_bar.dart`: `myOpenVisitProvider` (the person's visit from Start the trip to the end of the meeting)
  and `VisitBar`, above the phone tab bar in `app/shell.dart`. After 2 hours it asks "Still in the meeting?".
- Moving a visit asks who asked for it (`visit_move`, `by` customer or us); Another time on the visit opens
  it with The customer picked.
- My Day shows one row per visit (`my_day/my_day_visit_row.dart`): the call before leaving folds into the
  visit's row, which moves through its steps with one button.
- Needs attention: `visit_no_result`, a meeting Arka closed at 8:30 pm, until its result is given.

## Build 16, F2 and Step 2 C: End the meeting, the quote desk

- `lead_meeting_end.dart`: `MeetingEndPage` (End the meeting: the requirement and the photos as musts, with
  "The customer did not allow photos" and its reason; how ready; the quote three ways, a technical survey,
  booked, not interested), opened by `openMeetingEnd` from the visit card, the visit bar, and the card that
  asks for the result of a meeting Arka closed at 8:30 pm (`MeetingLeftOpenCard`). It calls `meeting_end`;
  the opener then runs what comes next (the close, Make the quote, the technical check, Won).
- Ask once: after a Connected call that is not the first, the sheet asks only own house, the bill and when
  they decide (`askOnceAnswers`), while missing.
- Activity folds a visit's steps into one line (`ActivityVisit`, `VisitFoldRow`).
- `quote_desk_screen.dart`: the quote desk (phone, from More) and the Windows Quotes page (`/quotes`): open
  requests by due time, ready to send, done in the last day; Open the lead, Being made, Give to, Call off.

## Build 16, F3: the site's location

- `lead_location.dart`: reads what the customer sent (coordinates, long Google and Apple links, plus codes,
  a short link for the server function `maps-link`, a live location refused), `routeTo`.
- `lead_location_ui.dart`: the Location line in Details (Paste location, Ask on WhatsApp, Open in Maps,
  Change), the check before saving (far-away warning from `crm.location.far_km`, refused outside India),
  the ask at booking, and Share to Arka (`share_in.dart`, Android; the manifest's SEND filter is added by
  `tool/platforms.sh`), filed on the lead opened last.
- Open in Maps opens the route (`openMaps` in `core/contact.dart`); Start the trip opens it in the same tap;
  the visit bar has the route button; a pin found wrong at the visit moves here in one tap.

## Build 16, G1 and G2: push and the update popup

- `calls/push_service.dart`: Firebase on the phone (settings from the build's dart-defines), its token to
  `push_register`, taps open the push's route, a dial push dials. The server function `push` sends.
- Call on the tablet or the PC: `dial_on_phone` makes her own phone dial when she has one with Arka.
- `updates/update_prompt.dart`: the popup on opening while a newer build is out (3 a day, 2 hours apart).

## Build 16, Step 2 D: the technical survey and the Visits page

- The technician's screen (`my_day/site_check_screen.dart`) gains the survey's visit (Start the trip with the
  route, I have reached against the pin) and the guided form (`my_day/tech_survey.dart`, `site_check_survey`),
  before the result as before.
- `visits_board_screen.dart`: the Windows Visits page (`/visits`): the day's visits to give an executive, each
  executive's visits with where they stand, the technical surveys, and for the CEO the visits of the last 7
  days to check (Not verified, no photos, the pin moved over 1 km).

## Build 16, finishing (request R41, 26 Nov)

- The follow-ups after a quote go by the rating in the database (`private.quote_days`); nothing in the app
  works them out. Settings, Sales, After the quote shows the three lists.
- `quote_task_sheet.dart`: The office is a quote request (`quoteRequestAdd`) with a note, the budget, Urgent
  and who sends; me or a named person stays a quote task.
- `lead_meeting_end.dart`: Urgent and who sends for the office; `ConnectionGroup` (from
  `lead_page_details.dart`) shows the bill photo and the connection facts with their Edit.
- `lead_visit_steps.dart`: Leave by on the confirm and leave steps; the clock picture while waiting at the door.
- `lead_rules.dart`: `missedVisit` (the outcome sheet's Book the visit again), `roofNotSeen` (the quote's
  "Estimate, roof not seen").
- `lead_location_ui.dart`: `LeadLocationLine` (the first call form's Home block), `pickLeadForLocation` and
  `leadsForLocation` (Share to Arka with no lead opened); Add a lead pastes a location and saves it once the
  lead is made.
- `won_moment.dart`: `WonMade` (what the Won page returns) and `WonMomentPage`, its board.
- `leads_screen.dart` and `leads_queue_widgets.dart`: the LeadsQueue board on the phone (count line, views in
  one row, `UpNextCard`, two-line `QueueRow`) and the LeadsWindows board on Windows (`WhoseMoveStrip`, the
  columns Lead, Rating, Stage, Whose move, Due, Wants, Last contact).

## Build 18: follow-ups that cannot be gamed (solution section 21)

- The Next action sheet moves a follow-up three ways (`LeadWords.moveReasons`, `moveKinds`, `moveLines`): The
  customer asked, My day is full, Waiting on our side; `MovePlan.kind` goes to task_move's `p_kind`. Not reachable is
  a try made from the phone, never a move.
- The outcome sheet: a typed No answer, Busy or Switched off (not in the call log) asks for no next action and says
  why (`_typedTry`, when `CrmSettings.followUpRulesOn`); Collect the booking is a next action type
  (`timedTypes`), picked with Ready to book, a day within `collectBookingDays`, closed only by Won.
- `LeadTask` carries `dueFirst`, `movedByUs`, `waitsOn` and `dueDay` (late counts from it).
- `scorecard_screen.dart`: the Monday scorecard (`/leads/scorecard`; Scorecard in the sidebar and in More for
  `leads.all`, `leads.watch`, `view.all`).
- The new error codes have words in `LeadsRepository.explain`.

## The roof design (request R95, 7 Dec 2026)

- `roof_design.dart`: the Roof design section of a lead (`RoofDesignSection`), first on the Details tab and on the
  technical survey's screen (`my_day/site_check_screen.dart`). `roofPlansProvider(leadId)` reads `roof_plans`
  (live), the plans SuryaX keeps on the lead. A tap opens the design PDF in Arka (`RoofDesignPdfPage`: the
  bytes come from the `drive` function, action `roof_pdf_get`, the pages are drawn with `Printing.raster`, and
  Share hands the file on). The SuryaX button, for whoever has `suryax.use` on an Android phone, opens
  `suryax://plan/<id>`, or `suryax://lead/<lead id>` when the lead has no plan yet. With no plan and no
  SuryaX the section takes no room at all.
