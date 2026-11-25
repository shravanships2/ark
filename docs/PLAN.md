# Arka: the plan and every request

The whole plan, and every request or order from Bharat with what was done about it. Read
`docs/HANDOVER.md` first; this file is its companion.

- Last updated: 26 Nov 2026, 12:18 am IST.
- Master copy: `docs/PLAN.md` in the repository `shravanships2/ark`. The claude.ai project "STG Whole
  workflow" holds the same text as `claude/arka-plan-and-requests.md`.

## 1. How to use this file

- **A new request from Bharat** gets a row at the top of the request log (section 8) before the work
  starts: the date and time, what he asked in plain words, and the status In progress. When the work is
  done, write what was done and where it is (commit, doc, artifact), and set the status.
- **Statuses:** Done; In progress; Approved, not started; Waiting on Bharat; Proposed (waiting for his yes);
  Replaced (name the request that replaced it).
- **A request that changes the plan** also changes sections 2 to 4 here and the Now section of
  `docs/HANDOVER.md`.
- **The newest request wins** over older docs. If it contradicts an earlier decision, ask Bharat before
  building, and write his answer here.

## 2. The plan in one view

| Phase | What | State |
| --- | --- | --- |
| 0 Accounts | Google, GitHub, Supabase and Firebase are done; the signing key, Drive, Meta and WhatsApp, the domain, Make.com, Agentive and Play Console are left | Partly done |
| 1 Draft | Product draft v2, 101 decisions (31 Oct to 1 Nov) | Done |
| 2 UI | 47 boards (1 Nov); the Leads rework boards (2 Nov); the new UI boards (14 Nov, approved 23 Nov); the Leads boards in the new look (24 Nov, approved except the stage card and the ring) | Done; the new UI goes into Build 16 with the Leads screens |
| 3a Foundation | Logins, roles, people, customers, the step recipe, location, offline, the Drive test | Done in Build 15; the Drive test runs once Drive is connected |
| 3b CRM | Leads, follow-ups, visits, surveys, quotes, IVR, website leads | Mostly done; reworked next in Step 1 and Step 2 (section 3) |
| 3c Operations | Tasks, steps, waits, issues, escalations, documents, photos, scanners | Mostly done; the rest is on hold with Jobs (section 4) |
| 3d Money and customers | Receipts, collections, loans, WhatsApp, the tracking page | Money and loans done; the rest is on hold with Jobs (section 4) |
| 3e Owner and import | Settings, running jobs import, dashboards, reports, backups | Settings and the running jobs import done; the rest left |
| 3f Quote Maker | Quote Maker v2.11 inside Arka | Not started; it is Step 2 now |
| 4 Pilot | 2 weeks live with 5 new jobs and all running ones | Not started |
| 5 Go-live | 1 week; training for each role; job updates leave WhatsApp groups, sheets and paper | Not started |

Builds so far: Builds 11 to 13 (1 to 2 Nov: the design system rebuild, the roles editor, the step recipe);
Build 14 (11 Nov: notes 2 to 22 and the Leads rework); Build 15 (14 Nov: notes 23 to 49, the Torrent, DVVNL
and loan steps, outside work, the roles, field phones, the rest of sprint 3a). Each build's test list is in
`docs/testing-notes.md`.

**Since 24 Nov (request R25):** Jobs are on hold, as they are in Build 15. The sprint is leads, quotes,
inventory and attendance, in this order: the solution with no code (`docs/leads-visits-quotes.md`,
approved and locked 24 Nov, request R26), Step 1 the leads, Step 2 the quotes and the technical survey,
then inventory and attendance.

## 3. Next: Step 1 and Step 2

The spec for both steps is `docs/leads-visits-quotes.md`: sections 1 to 15 are approved and locked (24 Nov),
sections 16 (the site's location) and 17 (the update popup) are approved and locked (25 Nov, R36). Step 1 started on 25 Nov, 4:47 pm (R37), with Part A; the code started at 5:17 pm (R38) on the `build16` branch, piece by piece in the order of `docs/build-16.md`: B1 (the 3D pictures, the WhatsApp icon, the Jobs label), D1 (the rating), B3 (the app icon), D2 (the first call form), D3 (closing with a reason) and E1 (Progress) are done.
Each step is one build with one release and a test list in `docs/testing-notes.md`. Inside a step the
parts are done one after the other, each saved on GitHub with its checks passing before the next starts.

**Step 1: the leads (Build 16)**

| Part | What | State |
| --- | --- | --- |
| A | Boards for what changes: the Progress card and the 4-part ring (the lead page on the phone and on Windows, the rows, the pipeline cards), the visit steps, the meeting and its results, the visit bar, the visit row, Ask once, the first call form on the phone and the tablet, the close sheet, the update popup (section 17) and the Location line with its check card (section 16). What each approved sketch showed is in `design/new-look/README.md`. On the UI polish canvas and in `design/new-look/leads/` | Drawn 25 Nov (R37): 11 new boards on the canvas page "Step 1: new screens" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-step1) and 9 Leads boards redrawn; the list is in `design/new-look/README.md`. Approved 25 Nov, 5:17 pm (R38) |
| B | The new look's shared pieces: the boards rendered to PNG; the tokens and components in `app/lib/core/ui` (`docs/HANDOVER.md`, section 5). The Jobs screens keep their layout. The official app icon (Android adaptive icon and notification mark, Windows `.ico`) and every icon as a picture from the 3D set in `design/new-look/art3d/` (each of the app's 82 line icons gets its picture; arrows, a tick in text and the glyph on a filled button stay lines). WhatsApp buttons carry WhatsApp's own icon, unchanged (section 14; the file comes from Bharat) | Approved 23 Nov; the app icon and the 3D icons approved 25 Nov. The 3D pictures, the WhatsApp icon and the Jobs label done 25 Nov (B1), the app icon too (B3); the tokens (B2) wait for his answer on the Jobs screens |
| C | Home, the Leads screens, My Day and More to their boards | Approved 23 and 24 Nov |
| D | The lead rating, Hot, Warm or Cold, in the database and on every Leads screen (solution, section 2). The first call form with the loan pre-check (section 12) and closing with a reason (section 13) | Approved 24 Nov. The first call form (D2) and closing with a reason (D3) done 25 Nov. The rating done 25 Nov (D1): every Leads screen, Why Hot, the Hot queue, Hot first each day, Hot leads not touched on Needs attention; the follow-up days after a quote by rating come with Step 2 |
| E | Progress in place of the stage line, and the stage words (section 3) | Approved 24 Nov. Done 25 Nov (E1) |
| F | The visit steps, the meeting and its results, the customer's code behind its switch (sections 4 to 6). The visit bar, one row per visit, Ask once (section 11). The small drawings at their places (section 14, files in `design/new-look/art/`). The requirement and the photos as a must at every meeting (section 15). The site's location: Paste location, Share to Arka, the check, Open in Maps (section 16) | Approved 24 Nov; the code needs the WhatsApp updates number; section 16 approved 25 Nov |
| G | Push notifications through Firebase (note 33): a new lead, a missed call from a customer, time to leave for a visit; nothing else rings. With section 12: Call on the tablet makes her own phone dial. The update popup on opening, at most 3 times a day (section 17, note 72) | Planned 14 Nov; the popup approved 25 Nov |
| H | The merge, the release, and the Build 16 test list | |

**Step 2: the quotes and the technical survey (Build 17)**

| Part | What | State |
| --- | --- | --- |
| A | The price list worked out with Bharat (items, costs, margins, GST, subsidy); boards for the quote at the site, the Quote desk and the survey form | Needs Bharat |
| B | The price list in Settings and the quote at the site, by the rules of Quote Maker v2.11 (note 35, solution section 7) | Approved 24 Nov |
| C | The quote request and the Quote desk; the Windows page Quotes | Approved 24 Nov |
| D | The technical survey: the request, the technician's tasks, the visit steps, the guided form; the Windows page Visits (section 8) | Approved 24 Nov |
| E | The merge, the release, and the Build 17 test list | |

- If Bharat sends Build 15 test results first, they become notes 75 onward in `docs/testing-notes.md`.
  Leads results go into Step 1; ask him about the others, because Jobs are on hold.
- The number shown in the app is the App workflow's run number (Build 15 was run 15). If the signing-key
  rebuild of Build 15 runs first, it takes number 16 and Step 1 shows as Build 17. The docs call Step 1
  Build 16 and Step 2 Build 17 either way.

## 4. Later, and on hold

**In this sprint, after Step 2: inventory and attendance.** Bharat gives the requirements and each gets a
written solution first. What exists today: attendance has the selfie check-in and check-out, late after
10:10, the office pin and approvals; inventory has only the dispatch list and typed serials.

**Leads and quotes, later**

- The Make.com greeting (needs his scenario); Agentive call logs and click-to-call (needs the Telephony API
  on his plan); website and Meta leads (need the website form and the lead intake token).
- The Windows pages Sales team and Calls.
- Dashboards with the funnel (note 45); attendance reports with Excel export; nightly backups to Drive; old
  leads typed in from the old CRM.
- Off-grid polish for quotes (needs 2 or 3 of his real off-grid jobs).

**Jobs, on hold since 24 Nov.** Jobs stay as they are in Build 15: nothing below is worked on until Bharat
says so.

- The new look's Jobs boards: the 9-segment ring, jobs grouped by whose move, the job page, Jobs on Windows
  (approved 23 Nov, waiting).
- The +1, +3 and +7 day escalations; photos, the document scanner and the serial camera (need the Drive
  connection).
- The Windows pages DISCOM desk, Serials and dispatch, Money and Bank desk; the generated bank letters.
- WhatsApp updates to customers (need the updates SIM, a Meta business portfolio with verification and INR
  billing) and the customer tracking page.
- The installation calendar (note 38); sounds; warranty claims; washing visits; the link to the Roof
  Planner and the 3D roof planner Bharat is designing.
- His open answers on Jobs: the corrected loan process, the small DVVNL point, the Torrent survey timing,
  the default days on the new job steps, decision 36.
- The pilot (2 weeks) and the go-live (1 week) come after Jobs are back.

## 5. Waiting on Bharat

| What | Since | Needed for |
| --- | --- | --- |
| Before any public release: Meta's official WhatsApp icon from its brand page (https://about.meta.com/brand/resources/whatsapp/whatsapp-brand), to replace the one he attached on 25 Nov | 25 Nov | A Play Store release |
| The name of the person for technical surveys, if it is not Saurav | 24 Nov | Step 2 |
| The price list (items, costs, margins), worked out together at the start of Step 2 (note 35) | 11 Nov | Step 2: the quote at the site |
| The requirements for inventory and attendance | 24 Nov | After Step 2 |
| Test Build 15: 28 checks in `docs/testing-notes.md`. First the signing key, the install, the demo data, Sonveer and Mukesh added, and Pankaj, Aryan and Gaurav marked tracked | 14 Nov | Leads fixes inside Step 1; Jobs fixes wait |
| The Android signing key: run "Make the Android signing key" once (`docs/ACCOUNTS.md`, section 6) | 13 Nov | One-tap updates without reinstalling |
| The Google Drive connection (`docs/ACCOUNTS.md`, section 7). On 14 Nov he said he will do it later | 13 Nov | Photos, scanners, documents, the Drive test |
| The website form, the Make.com scenario and the lead intake token (note 34) | 31 Oct | Leads arriving by themselves, the greeting |
| The corrected loan process: does JanSamarth need the customer's one-time code; what the handover waits for; when the customer pays his share; the rest of the bank steps | 14 Nov | Loan jobs (on hold with Jobs) |
| The small open point in the DVVNL process he mentioned | 14 Nov | DVVNL jobs (on hold with Jobs) |
| Torrent: days from the installation upload to the Torrent survey (7 is used) | 13 Nov | The Torrent wait (on hold with Jobs) |
| Confirm that the Operations manager verifies, reverses and refunds money | 13 Nov | Roles |
| Anjali's status card was built as proposed; say if it should change | 13 Nov | Leads |
| The default days on the new job steps (JanSamarth 1, bank file 2, bank file submitted 2, JE signature 3, signed file submitted 2, WCR file 3, JCR 1; redeem checked after 7 days on Torrent and 15 on DVVNL; an issue due in 3 days). Each can be changed in Settings, Jobs, Steps of each stage | 14 Nov | Job timing (on hold with Jobs) |
| Agentive: is the Telephony API on his plan, and do calls from their app show in the call history | 31 Oct | Call logs, click-to-call |
| The WhatsApp updates SIM, the Meta business portfolio and its verification by Meta; access to the domain's DNS | 22 Oct | The customer's code at a visit (Step 1); later WhatsApp updates and the tracking page |
| Before their sprints: the dispatch item list (decision 52), banks and branches (before 3d), off-grid jobs (before 3f), the cheque deposit branch and who deposits (70), the office phone model (34), the PC screen size (35) | 31 Oct to 1 Nov | Those sprints |

## 6. Open decisions

- **36:** loan jobs: is a balance not paid with the token asked for before dispatch (as built) or after
  installation?
- **42:** do jobs and leads open as a list (as built), with the board one tap away?
- **43:** do the 6 lead stages and 9 job stages match how ST Green runs a job? For leads, R25 answers it:
  the stage line does not, and Progress replaces it (approved 24 Nov). The job stages wait with Jobs.
- **69:** the numbers as drawn: the 7 pm quote deadline, the ladder at 1, 3, 5, 7 and 10, and the lead score
  rules (a ₹2,500 bill, 30 days, 3 tries)? The lead score rules are replaced by the rating's numbers in
  decision 1 of the solution (approved 24 Nov).

## 7. Decisions since the product draft

The 101 decisions of 31 Oct to 1 Nov are in the product draft
(https://claude.ai/artifact/GETLtEN6HWSGm3uXrrM7Td). The ones taken since:

| Date | Decision |
| --- | --- |
| 1 Nov | The app is named Arka (it was Savera); one Apple-style look; the registration order as the staff notes had it (decision 100); steps stay granular, their owner ticks them, the CEO or manager can close a stage (101) |
| 2 Nov | Back to the sprint plan in order, check by check; the Leads rework approved; the glossary (note 19): Nurture, Disqualified, Tentative, Lead score, Booking amount, Margin money, Loan disbursement |
| 2 to 11 Nov | Money is a receipts ledger; steps need proof to finish, with a 10-second undo and reopen with a reason; calls are placed from Arka and read from the phone's call log, never recorded; new leads land with Anjali only; two watch switches for Anjali |
| 13 Nov | Name correction and load enhancement only after the token; the CEO, Founder and Operations manager roles, and the "Shravan (Manager)" login removed; giving tasks and planning trips for the document coordinator, the Operations manager and the CEO; an issue holds its step unless marked small; location stops kept 7 days; one build, not three |
| 14 Nov | DVVNL: no estimate and no survey; the file is signed by the JE of the customer's subdivision and submitted at Kamla Nagar; the last 15% before the handover |
| 23 Nov | The new UI (the 9-segment ring, jobs grouped by whose move, the look rules) goes into Build 16 |
| 24 Nov | The Leads boards in the new look are approved except the stage card and the ring. Jobs are on hold as they are in Build 15: the sprint is leads, quotes, inventory and attendance. A big change gets a written solution with no code first. The order: Step 1 the leads (Build 16), Step 2 the quotes and the technical survey (Build 17), then inventory and attendance |
| 24 Nov, 3:58 pm | The solution `docs/leads-visits-quotes.md` is approved and locked with its ten defaults: the rating (Hot within 15 days and a talk in the last 7; Cold after 60 days, 3 unanswered tries or 21 quiet days), Progress and the 4-part ring, the call 60 minutes before a visit, the 15 minute wait, a meeting without the code allowed and marked Not verified, the Quote desk with Shravan, technical surveys by Saurav without the code, two builds, the Jobs screens keeping their layout. New UI is proposed only where it is needed |
| 24 Nov, 4:23 pm | Yes to all of sections 11 to 14: the visit bar, one row per visit, Ask once; the first call form with the loan pre-check (three phase only from 5 kW; a loan is easy under 55; ITR is asked only when they have no registry; with no registry and no ITR no loan); closing with a reason, where the reason files the lead as Lost, Nurture or Disqualified; small drawings at empty lists and moments, no emojis inside the app. No code until he says so |
| 24 Nov, 4:41 pm | At every meeting the requirement and the photos are a must. Photos can be skipped only when the customer does not allow them, with a reason. Then the quote as before: a request to the office, the executive's own task, or made right there. No task for missing photos. Part of Step 1 |
| 25 Nov, 12:31 am | The official app icon is the ST Green roof with its solar panel and the sun, from logo sheet 11A. The artwork is to follow the logo's glossy 3D finish where that looks good (the 3D set is drawn and waits for his yes) |
| 25 Nov, 11:58 am | The 3D pictures are approved and every icon and drawing in the app uses them: 51 pictures so far; the rating is a flame, a sun or a snow ball beside its word. Only arrows, a tick in text and the glyph on a filled button stay plain lines. This replaces the look's rule of line icons and the line drawings of 24 Nov |
| 25 Nov, 12:14 pm | WhatsApp buttons carry WhatsApp's own official icon, unchanged: the one icon outside the 3D set. A popup asks to update on opening, at most 3 times a day, beside the strip and the Updates page that exist (noted for Step 1). The site's location pasted from WhatsApp is proposed, not decided yet |
| 25 Nov, 12:26 pm | Yes to all of R35: the site's location (a visit can be booked without one; the far-away warning at 60 km; Share to Arka on Android; a wrong pin moved by the executive at the first meeting, a move over 1 km shown to the CEO) and the update popup (at most 3 a day, 2 hours apart, never over a visit or a form). Both in Step 1. No code until he says so |
| 25 Nov, 9:32 pm | Jobs take the new look (colours, type, cards, the 3D icons) with their functions and steps unchanged. Step 2 (the quote request, the Quote desk, the Windows pages Quotes and Visits, the technical survey) is built now without the price list; the quote made at the meeting waits for it. Everything goes to `main` in one merge when coded and checked |

## 8. Request log (newest first)

| # | When (IST) | What Bharat asked | What was done, and where | Status |
| --- | --- | --- | --- | --- |
| R40 | 25 Nov, 9:36 pm | The quote at the meeting: the executive notes the requirement and can make the quote right there, or asks the office; the request goes to him, and he makes it himself or gives it to anyone. Later he will give the prices of the parts, so that most of the time the executive builds the quote at the site. At 9:37 pm: he uses the CEO login, Shravan; give the sign-in numbers and passwords again at the end | Read as: the meeting ends in one of three. Make the quote now (opens the quote with the requirement filled in; prices typed by hand until the price list comes), Ask the office (a quote request to the quote desk, the CEO login by default, who makes it or assigns it with a deadline), I'll make it later (a task for the executive). Who sits at the quote desk is a Settings choice. The sign-in numbers will be given at the end with their roles; passwords are not written in a chat (they live only in GitHub's secrets), so the way to set them is shown instead. Before going on, the database tests were pinned to an office-hours clock (Wednesday 18 Nov 2026, 11:00 am IST), so the five that failed in the evening pass at any hour: 920 pass. Piece F1 is finished (10:04 pm): the visit bar, one row per visit in My Day, the 8:30 pm close of a meeting left open with Needs attention, and a move counted as the customer's or ours. F2 with the quote desk is finished (10:22 pm): End the meeting with its two musts and the quote three ways (made now with the price typed by hand, mine by 7 pm, or a request to the office); quote requests land with the CEO login, who makes them or gives them to anyone who makes quotes; the phone's Quote desk and the Windows Quotes page. F3 is finished (11:05 pm): the Location line with Paste location, Share to Arka on Android, the check, Open in Maps with the route. G2 is finished (11:19 pm): the update popup with What is new . Then G1 (push), B2 (the new look everywhere, Jobs included), the technical survey and the Windows Visits page were finished; C1 partly done. Merged into `main` at 11:57 pm (483f2a3) with the test list (`docs/testing-notes.md`) | Merged for testing: Build 16 released 26 Nov, 12:15 am (both apps, the test database updated); C1's board pass left |
| R39 | 25 Nov, 9:32 pm | (At 9:30 pm he asked why GitHub shows no push or release: answered that the code is on the `build16` branch and a release is made only from `main`.) Jobs: the functions and steps stay untouched, but their look and icons must match the new look. Begin the quotes, without the price calculator: build the quote section and complete everything decided for leads and quotes, nothing left. Say what is not built because of the WhatsApp API. Merge into `main` after everything is coded, to test | Read as: Jobs take the new colours, type, cards and 3D icons with their functions unchanged (this answers the question of 6:35 pm; the label stays); Step 2 joins this build without the price list and the quote made at the meeting; one merge to `main` at the end with the test list. The WhatsApp list was given in the chat (the code at the visit, the messages Arka would send itself, the location arriving by itself; on Jobs the updates and the tracking page) | In progress |
| R38 | 25 Nov, 5:17 pm | He attached a WhatsApp icon: use it, or change it to our design. Start coding Step 1, the leads, all its features; leave the quotes for now. Change nothing in Jobs, only put a label on them saying they are sample data and not fully built yet | Taken as his yes to the Part A boards. The WhatsApp buttons use his file as it is (`app/assets/brand/whatsapp.png`); it is not redrawn in our finish, because Meta allows no changed versions of its logo, and it is not Meta's own file, so it is swapped for the official one before any public release. Step 1 code started on the `build16` branch, one part at a time (`docs/build-16.md`). Piece B1 is done: every icon place draws its 3D picture, WhatsApp buttons draw his icon, and Jobs keep their Build 15 look with a label over every Jobs page ("Preview. Jobs show sample data and are not fully built yet"). At 5:35 pm he added: no work on Jobs, only the leads, all of it. Quote features wait for Step 2. Piece D1 is done (6:29 pm): the rating, Hot, Warm or Cold, worked out by the database and shown beside the name on every Leads screen; Why Hot on the lead page; a Hot queue; Hot first inside each day of a queue; a Hot lead nobody touched for a working day on Needs attention; the numbers in Settings, Sales. The follow-up days after a quote by rating wait for Step 2, with the quotes | In progress: Step 1 code. B1, D1, B3 (the app icon), D2 (the first call form with the loan pre-check), D3 (closing a lead with a reason) and E1 (Progress and the ring) done, checks green. B2 (the new look's colours and type) waits for his answer: should the Jobs screens take the new colours and font (the 24 Nov decision) or keep their Build 15 look (his words today)? F1 (the visit steps) partly done: the database and the lead page's visit card; the visit bar, My Day rows and the evening close are next |
| R37 | 25 Nov, 4:47 pm | Yes, let's go: build Step 1 | Step 1 has started, in the locked order. Part A is drawn: 11 new boards (the visit step by step, when the visit does not go to plan, the visit bar, the customer's code, End the meeting, Ask once, closing a lead, the location check, the update popup, the first call form on the phone and the tablet) on the canvas page "Step 1: new screens" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-step1), and 9 Leads boards redrawn with the 4-part ring, the rating, Progress, visit words and the Location line. Files in `design/new-look/leads/`, the list and six small drawing choices in `design/new-look/README.md`. No app code | Part A drawn; approved 25 Nov, 5:17 pm (R38) |
| R36 | 25 Nov, 12:26 pm | Yes to all. Note it, do not build yet. This is done in Step 1, the leads | Sections 16 (the site's location, with its four defaults) and 17 (the update popup, with the 2 hour gap and no popup over a visit or a form) of the solution are approved and locked, with WhatsApp's own icon in section 14. All three are part of Step 1. Notes 72 to 74, the handover and the design notes say so. No code | Done and locked; Step 1 waits for his word. The WhatsApp icon file is still needed from him |
| R35 | 25 Nov, 12:14 pm | When a new version is pushed on GitHub, a popup to update when they open the app, 3 times in a day, and the update shown in the Updates tab: is this there already? If not, note it. Make the WhatsApp icon like the real WhatsApp, because the picture looks like text. In the customer's details, beside the address, add the location: customers mostly send it on WhatsApp, so Anjali can copy and paste it and the executive opens it straight in the maps app on his phone. A solution for this, no code yet | Answered. The update: the strip on opening and the Updates page exist since Build 15 (note 48); the popup with its limit of 3 a day does not, and is noted as section 17 of the solution, for Step 1, Part G. The WhatsApp icon: Arka will carry WhatsApp's own official icon, unchanged, from Meta's brand page (solution section 14). It is not drawn here, because Meta allows only its own file and no look-alikes; the file is needed from Bharat. The location: the lead already has a pin and Directions, but the pin can only be set by someone standing at the house. The solution is section 16: Paste location, Share to Arka, the check before saving, Open in Maps, and the pin made sure at the visit, with four defaults for him. A sketch was shown in the chat and is described in `design/new-look/README.md`. Notes 72 to 74. No code | Approved 25 Nov, 12:26 pm (R36). The WhatsApp icon waits for the file |
| R34 | 25 Nov, 11:58 am | Yes, now the app looks lively. Make the remaining icons too: WhatsApp, Log, Visit and Quote are not updated. Update everything, artwork and icons, with the new theme icons | The 3D set is approved and grows from 25 to 51 pictures. Every Leads board on the canvas is redrawn with them (tab bar, quick actions, menus, rows, timeline, the Windows sidebar with the app icon); arrows, a tick in text and the glyph on a filled button stay plain lines. Files: `design/new-look/art3d/` (SVG and PNG) and `design/new-look/leads/`; the rules and the mapping are in `design/new-look/README.md`; solution section 14; note 71. No code | Done in the design; built in Step 1 |
| R33 | 25 Nov, 11:45 am | Are all the icons covered, whatever the app needs so far? Show some screens with these icons used | Answered: the 82 line icons in the app stay; the 25 pictures cover every planned picture place in leads, visits, quotes and the technical survey; not drawn yet are six states (no search results, no network, an error, Lost, an update, check-in), inventory and Jobs. Five phone screens drawn with the pictures in use: Home in the morning, Leads with the rating and the 4-part ring, the lead page with the Progress card, the verified meeting with its two musts, Won. On the canvas (row "Screens with the pictures, Progress and the rating") and in `design/new-look/leads/`. Note 70. No code | Shown; the 3D set and these screens wait for his yes or changes |
| R32 | 25 Nov, 12:31 am | Work again on the artwork, the icons and the emojis: 3D and glossy like the ST Green logo he attached (sheet 11A), where that looks good. Make that logo's roof the official app icon. Design everything the app needs, on the design page. (Before it, on 24 Nov at 4:47 pm, he asked whether the stage display is updated on the design page. Answered no: it is locked in the docs and is redrawn in Step 1, Part A) | The app icon redrawn as a vector from the logo sheet, with Android and Windows sizes, the notification mark and a sign-in sample. A set of 25 small 3D pictures in the logo's finish with their uses (moments, the Home greeting, the rating, results). On the canvas: "The app icon" and "The 3D pictures, proposed" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#artboard-Art3D). In the repository: `design/new-look/art3d/` (SVG, PNG, the sheets) and the generator `leads/gen/b_art3d.py`. Solution section 14, the design README, note 69. No code | The app icon: decided. The 3D set: proposed, waiting for his yes or changes |
| R31 | 24 Nov, 4:41 pm | A simple solution: make the requirement and the photos mandatory at the meeting; only when the lead does not allow photos can the executive choose from options; then a requirement for the quote or the quote right there, as before. Note it, do not code, lock it in Step 1 | Section 15 of the solution rewritten as he said and locked: End the meeting stays closed until the requirement and the photos are in; the one way out for photos is "The customer did not allow photos" with a reason; the quote goes on as in section 6. Note 68. The solution is now locked in full, sections 1 to 15. No code | Done and locked; Step 1 waits for his word |
| R30 | 24 Nov, 4:37 pm | Yes to roof photos, but they are low priority when the customer is not interested: a must only when almost won or won. A task for every forgotten photo would clutter the phone. Another solution for this part only; the rest is good | Section 15 of the solution rewritten: offered in every meeting, skipped with one tap and a reason and no task; one task only when the lead is almost won, riding on a planned visit; a must at Won; it removes itself when the lead cools or closes; the CEO sees almost-won leads without photos. Note 67. No code | Replaced by R31 |
| R29 | 24 Nov, 4:33 pm | At the site, add a step where the executive photographs the roof. Most customers allow it, some only want the price. How to stop executives using that as an excuse, and what if they forget? (Before it, two questions answered in the chat: the final screens follow the approved sketches; Verified means the customer's code plus the place, Not verified means a meeting started without the code, with a reason and a photo) | Proposed as section 15 of the solution: a small must set of photos, Arka's camera only with time and place, the meeting cannot end without the photos or a reason, the customer is asked by the telecaller on the next call, the lead and the quote show "roof not seen", no booking without a roof seen, the CEO sees each executive's count. Note 66. No code | Replaced by R30, then R31 |
| R28 | 24 Nov, 4:23 pm | ITR is asked only when they have no registry. The call before leaving is good. Yes to all. If the artwork is designed now, do it first. Update the docs with everything locked so another thread can read it easily, save the designs for other threads too, and do not code yet | The solution is approved in full (its status line; sections 11 to 14; the ITR line). The artwork is designed: five drawings and three marks in `design/new-look/art/`, their sheet on the canvas (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#artboard-Art), and the generator that draws them. What the approved chat sketches showed is written in `design/new-look/README.md`, for the boards of Step 1, Part A. Notes 62 to 65, the handover and this plan updated. No code | Done. Step 1 waits for his word |
| R27 | 24 Nov, 4:12 pm | Does the visit allow the call before leaving and quick picks when the customer does not answer or moves it? Add emojis or art only where it makes sense, without clutter. A solution for the first call: Anjali on the phone, typing on a tablet, a simple form for the first call only (bill, size, on-grid, hybrid or off-grid, phase with three phase from 5 kW, structure if mentioned, own funds or loan; for a loan the registry and the bill in one name, the age, ITR when there is no registry; notes). Lost with a reason, picked or typed, in categories, in proper terms. No code yet; update the docs; then two steps as planned | Answered: yes, it is in the locked section 4 (note 61). Added to the solution as proposals: section 12 the first call form with the loan pre-check and the call from the tablet; section 13 closing with a reason, where the reason files the lead as Lost, Nurture or Disqualified; section 14 small drawings at empty lists and moments, emojis only in WhatsApp messages. Notes 61 to 64 in `docs/testing-notes.md`. Step 1 and Step 2 stay as they are; the new sections join Step 1 | Approved 24 Nov, 4:23 pm (R28) |
| R26 | 24 Nov, 3:58 pm | The UI and the plan look good: lock this version. He likes the Progress answer for the stages. Before building: look whether any other part of the UI needs a change of that kind, and propose it only if it is needed | Locked: the solution is approved with its ten defaults (its status line and section 10; section 7 here). The locked boards were checked against it. Three additions proposed in its section 11: the visit bar, one row per visit in My Day and Activity, Ask once on the sheet after a call. Everything else stays as locked | Locked; the three additions approved in R28 |
| R25 | 24 Nov, 3:28 pm | The Leads boards are fine except how the stages are shown. Jobs stay where they are for now: this sprint is leads, quotes, inventory and attendance, everything but Jobs. Rework the hot and cold rating and how the stages work (how to see that a visit is done when the quote can go before or after it). The visit: the call before leaving, a button when the executive starts for the lead, what happens when the customer does not answer, asks for another time or calls back later, and a meeting that starts only with a code sent to the customer on WhatsApp. In the meeting: the requirement, or the quote made there with the price worked out by the app with margin, or a request to the office that lands with Shravan, who can give it to anyone. The technical survey as a task for the technician, surveys only. First the solution with no code, then the leads (step 1), then the quote and the technical survey (step 2); then update the docs here and on GitHub | The requirements are notes 50 to 60 in `docs/testing-notes.md`. The solution, with no code, is `docs/leads-visits-quotes.md` (project: `claude/arka-leads-visits-quotes.md`): one lead rating (Hot, Warm, Cold) from fit, timing and contact; Progress in place of the stage line; the visit in steps (confirm, on the way, reached, meeting, result) with the customer's code; the meeting and its results; the price list, the quote request and the Quote desk; the technical survey; ten decisions for him. The plan is now Step 1 and Step 2 (section 3), Jobs are on hold (section 4), and `docs/HANDOVER.md` and `CLAUDE.md` say so | Approved and locked 24 Nov, 3:58 pm (R26) |
| R24 | 24 Nov, 1:15 am | Polish the UI of the Leads section so it looks like a finished product from a company, using the best apps as reference; then the same polish for the rest of the app outside Leads. Only the UI for now | Ten boards in the approved new look on the UI polish canvas, page "Leads and the rest" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-leads), and in `design/new-look/leads/`: the Leads queue, the lead page, Details, the sheet after a call and Add a lead on the phone; the list, the pipeline and the lead page on Windows; My Day and More. References: Pipedrive, Close, Attio, Linear, HubSpot (patterns only). No code and no new features. The rules are in `docs/HANDOVER.md`, section 5 | Approved 24 Nov except the stage card and the ring, which R25 replaces |
| R23 | 23 Nov, 4:47 pm | Continue the work from here with proper continuation, so no thread does something different; write a handover doc for future threads and a doc of the whole plan with every request and update; keep matching docs in the GitHub repository for Claude; first say whether this can work seamlessly | Confirmed. Wrote `docs/HANDOVER.md`, `docs/PLAN.md` and `CLAUDE.md` in the repository, with the project copies `claude/arka-handover.md` and `claude/arka-plan-and-requests.md`; the README points to them; `docs/build-15-status.md` marked as history | Done |
| R22 | 23 Nov, 4:47 pm | Put the new UI in the next run | The canvas boards were checked: unchanged since 14 Nov; copied into `design/new-look/`. Since R25 the look goes into Step 1 (Build 16) with the Leads screens, and the Jobs boards wait | Approved, not started |
| R21 | 23 Nov, 4:33 pm | Pull the whole context of the planning thread and every project doc and tell it in text; change nothing | A full summary in the chat: goal, process, what is built, what is next, what waits on him | Done |
| R20 | 23 Nov, 11:05 am | A check-in in the first thread | Restated that the ring and the whose-move grouping wait for his approval | Done; settled by R22 |
| R19 | 14 Nov | Review the UI as a senior product manager: what the job's picture should be, what a job row should show; the whole app feels like a side project; show a polished design, no code | Seven boards on the UI polish canvas (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a) | Done; approved in R22 |
| R18 | 14 Nov | The Google Drive steps | Steps given (`docs/ACCOUNTS.md`, section 7); he will do them later | Waiting on Bharat |
| R17 | 14 Nov | The Firebase steps | Steps given; he set it up ("Firebase is done") | Done; push is Step 1 (Build 16), Part G |
| R16 | 14 Nov | DVVNL answers: no estimate, no survey, the JE of the customer's subdivision signs, submitted at Kamla Nagar, the last 15% before the handover; the loan process is incomplete and will be corrected later | Built the same hour into Build 15 (836 database tests); the loan defaults kept | Done; the loan correction waits on him |
| R15 | 13 Nov | Usage at 94%: check where we are, split Build 15 into 3 parts, save notes of what is done and left, work on Part 1 only | `docs/build-15-status.md`; Parts 1 to 3 done in turn; Build 15 released 14 Nov, 1:17 pm | Done |
| R14 | 13 Nov | One build, not three: every note left, the rest of sprint 3a, the Torrent and DVVNL steps, the roles | The contract `docs/build-15.md` | Done (Build 15) |
| R13 | 12 to 13 Nov | The Torrent and DVVNL job steps; how DISCOM and bank work is stacked, given to someone else, and how a problem becomes a task; the roles CEO, Founder, Operations manager; two ideas from a competitor's ad; field phones (location, offline, one-tap updates, running jobs); the bank loan job | Notes 39 to 49 and the step tables in `docs/testing-notes.md`; built in Build 15 | Done; the loan part waits on him |
| R12 | 11 Nov | His checks of Build 14 | Notes 23 to 38 in `docs/testing-notes.md`; built in Build 15 except 33 (push), 34 (website leads), 35 (quote at the site) and 38 (installation calendar) | Done, those four open |
| R11 | 2 to 11 Nov | Build every decided note together with the approved Leads rework | Build 14, released 11 Nov (615 database tests, 234 app tests) | Done |
| R10 | 2 Nov | Rework Leads: the follow-up, the lead page, calling from the app, notes and call logs, the customer details, the history; propose before building | The Leads rework proposal (https://claude.ai/artifact/WJP2v8Hy6UP1EkexN2Sz3t), approved 2 Nov; its boards drawn | Done |
| R9 | 2 Nov | Notes 13 to 22: money as a receipts ledger, live updates, the DISCOM correction steps, proof for the estimate, misclick guards, proof to finish a step, proper words, lead access, Anjali's watch switches | `docs/testing-notes.md`; built in Build 14 | Done |
| R8 | 2 Nov | His first checks of Build 13, as the CEO and as Anjali | Notes 1 to 12 in `docs/testing-notes.md`; built in Build 14 | Done |
| R7 | 2 Nov | Go back to the sprint plan in order, check by check, with a table of what to check in each sprint and as which login | The sprint checks table in the product draft; sprint 3a finished in order (Builds 12 and 13) | Done |
| R6 | 1 Nov | The first builds look like a school project, nothing like the approved designs | The design system in `app/lib/core/ui`, the boards in `design/`, screenshot comparisons; every screen rebuilt | Done |
| R5 | 1 Nov | The registration order as the staff notes had it | Decision 100; a database migration | Done |
| R4 | 31 Oct to 1 Nov | Answers in eleven rounds: roles, follow-ups, visits, attendance, money, quotes, cancelling, the look, the name | Decisions 1 to 101 in the product draft; 47 boards; the name Arka | Done; a few decisions still open (section 6) |
| R3 | 31 Oct | Add the sales CRM before the sale; native Windows and Android apps; the cheapest database; photos and a serial scanner; the draft first, then the UI, then the app | Product draft v2 (https://claude.ai/artifact/GETLtEN6HWSGm3uXrrM7Td) | Done |
| R2 | 22 Oct | Customer messages and a customer page like SuryaHub's | Reviewed; carried into the tracking page design | Done |
| R1 | 22 Oct | The app for after the token: the solution in text first, then the UI, then the build; low cost, no upkeep, WhatsApp updates, push, tasks | The v1 spec (project doc `backend-app-notes.md`) | Done; grown into v2 |
