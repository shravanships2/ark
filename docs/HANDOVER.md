# Arka: handover for the next thread

Read this first, before any work on Arka. It says where things stand, what comes next and how to work, so
every thread continues the same plan instead of starting its own.

- Last updated: 3 Dec 2026, 10:25 am IST, by the continuation thread in the claude.ai project "STG Whole
  workflow".
- Code on `main`: Build 20, everything on the list (request R90): after the visit (section 25), leave, the lead
  code, the quote in the simple design, the responsive pass and live location, with the fixes of notes 101 to 106;
  merged 2 Dec (commits 7a88a33 and 04fbfe6) for Bharat to test, on top of Build 19; released as "Build 24" in the
  app (the App workflow's run 24), signed with the ST Green key like every build since "Build 22".
- Master copy: `docs/HANDOVER.md` in the repository `shravanships2/ark`. The project holds the same text as
  `claude/arka-handover.md`. The companion is `docs/PLAN.md` (project: `claude/arka-plan-and-requests.md`).

## 0. How every thread works

1. **Read in this order:** this file; `docs/PLAN.md` (the plan and every request from Bharat, newest
   first); `CLAUDE.md` (the rules for the code); then what the task needs (section 7).
2. **Check that nothing moved:** run `git log origin/main -5` and read the top of the request log. If either
   is newer than this file, the newer state wins: read it before doing anything.
3. **Do what Bharat asks, in his order.** Bharat Tyagi is the product owner. Start nothing he did not ask
   for, and change no decision he made without asking him. When his words and an earlier decision disagree,
   ask him.
4. **One thread works at a time.** If another thread is building, stop and ask Bharat which one continues.
5. **After every step, update both docs:** the Now section here, and a row in the request log of
   `docs/PLAN.md` with what was asked, what was done and what is left. Commit both to `main`, then copy both
   into the project. A step is not finished until the docs say it is.
6. **Never leave work only in a session folder.** Cloud folders vanish between sessions: commit and push a
   branch before stopping, work in progress included. Near the usage limit, save first and write down what
   is done and what is left.

## 1. Now

| | |
| --- | --- |
| Test build | Build 20 in the docs (contract `docs/build-20.md`, test list "Build 20: what to test" in `docs/testing-notes.md`, checks 1 to 32), merged into `main` 2 Dec at 3:36 am IST (7a88a33; a wording fix merged at 3:44 am, 04fbfe6) and released at 3:58 am as "Build 24" in the app (the App workflow's run 24, Android and Windows); the Database workflow (run 21) applied the eight Build 20 migrations to `arka-test` and deployed the server functions, `push` with the wakes of live location. The demo data is loaded again (run 4: 30 leads, 10 jobs, 28 open lead tasks, 2 service tickets, with a feedback call waiting, a concern and two leaves). Before it: Build 19 in the docs (contract `docs/build-19.md`, test list "Build 19: what to test" in `docs/testing-notes.md`), merged into `main` 29 Nov (f976c01) and released as "Build 21" in the app (the App workflow's run 21, Android and Windows); the Database workflow (run 18) applies `20261129120000_build19_next_action.sql` to `arka-test` and deploys the server function `release`. The new demo story is loaded on `arka-test` ("Load demo data (test database only)", run 3: 30 leads, 10 jobs, 26 open lead tasks, 2 service tickets). Before it: Build 18 in the docs (contract `docs/build-18.md`, test list "Build 18: what to test" in `docs/testing-notes.md`), merged into `main` 29 Nov at 2:21 pm IST (af3dcfb) and released at 2:39 pm as "Build 20" in the app (the App workflow's run 20, Android and Windows); the Database workflow applied `20261129100000_build18_products.sql` and `20261129110000_build18_follow_ups.sql` to `arka-test`. Before it: released 26 Nov 2026 at 8:12 pm IST as "Build 19" in the app (the App workflow's run 19; "Latest test build" on GitHub), from `main` at 8aeb6c9: Build 17 in the docs (the quote maker; contract `docs/build-17.md`) with a fix to page 1 of the quote PDF (the kW line and the chips were left out: a centred chip in a Wrap took the whole width). Before it, at 7:41 pm, "Build 18" from 6663b29, the merge of Build 17. The Database workflow applied `20261127100000_build17_products.sql` and `20261127110000_build17_quote_maker.sql` to `arka-test`. Before it: "Build 17" in the app, 26 Nov at 1:51 am, from 9d775de: Build 16 in the docs with its finishing (f7d0bc7) |
| Live use | None yet. Everything runs on the test database `arka-test` |
| Last step | 24 Nov, 4:23 pm (request R28): Bharat said yes to all of it. The solution `docs/leads-visits-quotes.md` is approved and locked in full: sections 1 to 10 (the rating, Progress, the visit, the code, the meeting, quotes, the technical survey; R26) and sections 11 to 14 (the visit bar, one row per visit, Ask once, the first call form with the loan pre-check, closing with a reason, the small drawings; R28). The drawings are designed and saved. No app code changed, and none is to be written until he says so |
| Since then | 24 Nov, 4:33 to 4:41 pm (requests R29 to R31): photos at the site. After two longer versions he chose the simple rule, now section 15 of the solution, locked: at every meeting the requirement and the photos are a must; photos are skipped only when the customer does not allow them, with a reason (note 68) |
| After the lock | 25 Nov (requests R32 to R34), design only: the official app icon is the ST Green roof from the logo; a set of 51 glossy 3D pictures in the logo's finish is approved and is now every icon and drawing in the app; all Leads boards are redrawn with them, and five new screens show them in use (Home, Leads with the rating, the lead page with Progress, the verified meeting, Won). Files: `design/new-look/art3d/` and `design/new-look/leads/` |
| Then | 25 Nov, 12:14 pm (request R35), docs only. Three things. The update popup: the strip and the Updates page exist (note 48); a popup on opening, at most 3 times a day, is noted for Step 1 (solution, section 17). The WhatsApp icon: Arka will carry WhatsApp's own official icon, unchanged, in place of the green bubble (section 14); the file must come from Bharat. The site's location: a Location line under the Address, filled by Paste location or Share to Arka from what the customer sent on WhatsApp, checked, and opened in the phone's maps app (section 16). Bharat said yes to all of it at 12:26 pm (request R36): sections 16 and 17 are approved and locked, built in Step 1, no code yet. Notes 72 to 74 |
| Now | 25 Nov, 4:47 pm (request R37): Bharat said "let's go, build Step 1". Part A is drawn: 11 new boards on the canvas page "Step 1: new screens" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-step1) and 9 Leads boards redrawn on "Leads and the rest" (the 4-part ring, the rating, Progress, visit words, the Location line, one row per visit). The list and six small drawing choices are in `design/new-look/README.md`, section "Step 1, Part A". No app code until he says yes to them |
| Code | 25 Nov, 5:17 pm (request R38): he approved Part A and said "start coding Step 1, the leads, leave the quotes". The code is built on the `build16` branch in the order of `docs/build-16.md`. Done: B1 (the 3D pictures at every icon place, his WhatsApp icon, the Jobs label) and D1 (the rating: worked out by the database, shown beside the name on every Leads screen, Why Hot on the lead page, a Hot queue, Hot first inside each day, a Hot lead nobody touched for a working day on Needs attention, the numbers in Settings, Sales; checks green) B3 (the app icon on Android and Windows, from `tool/app_icons.py`) D2 (the first call form in the call sheet with the loan pre-check, saved as she types) D3 (Close the lead with a reason from Settings) and E1 (Progress in the stage card, the ring of 4 parts, "visit not done"; `build16` at 839e1a1). At 5:35 pm he said: no work on Jobs, only the leads, all of it. Asked him at 6:35 pm: the new look's colours and font are shared, so B2 would change the Jobs screens' colours and font (the 24 Nov decision says they take them; his words today say change nothing in Jobs). B2 and C1 wait for his answer. F1, the visit steps, partly done (`build16` at ffb7147): the database and the lead page's visit card. Left in F1: the visit bar, one row per visit in My Day, the 2-hour prompt and the 8:30 pm close of an open meeting |
| Build 16 | 25 Nov, 9:32 pm (request R39): Jobs take the new look and icons, their functions untouched. Build the quotes now without the price calculator, finish everything decided for leads and quotes, then merge everything into `main` for him to test. Order: the clock-dependent database tests, the rest of F1, F2, F3, G1, G2, B2 and C1 (Jobs included in the look), then Step 2 without the price list (the quote request, the Quote desk, the Windows pages Quotes and Visits, the technical survey), then the merge and the test list. At 9:36 pm (request R40) he set the quote flow: at the meeting the executive makes the quote at once (price typed by hand for now) or asks the office, which goes to the quote desk, the CEO login Shravan by default, who makes it or assigns it. The database tests now run on a fixed office-hours clock: 920 pass at any hour. F1 done (10:04 pm, `build16` at b1367c7): the visit bar, one row per visit in My Day, the 8:30 pm close; F2 with the quote desk done (10:22 pm, `build16` at 40c868a): End the meeting, quote requests, the Quote desk and the Windows Quotes page. F3 (the location) done, both apps built (11:05 pm, 426e2d7); G2 (the update popup) done (11:19 pm, `build16` at edc9d19). G1 (push), B2 (the new look everywhere, Jobs included), the technical survey and the Windows Visits page done; C1 partly done. **Merged into `main` at 11:57 pm (483f2a3)** with the test list in `docs/testing-notes.md` |
| Newest | 7 Dec, 4:56 am (request R94), from the SuryaX thread: **SuryaX works on Arka's leads.** Part 1 of 3 is the database (`20261207100000_suryax_roof_plans.sql`, `supabase/SCHEMA.md`, "SuryaX on the leads"): the person right **Use SuryaX** (it shows on each person's page by itself; the holders of People and roles have it), the table `roof_plans` (one SuryaX plan per row, on its lead, read by whoever sees the lead) and six functions for SuryaX (its login check, the leads to pick, a lead's facts, save with versions, open, a person's plans). No PDF or video is kept, only the plan. 1267 database tests pass. Part 2, next: a Roof design card on the lead page with Open in SuryaX (Arka app). Part 3 is SuryaX alone (its backup folder on the phone, the video). Before it, 3 Dec, 10:02 am (request R93): his test of Build 20, answered with **a solution and boards, no code** ("rework the UI and the follow-up logging system, make a smart solution or a design, without coding yet"). Notes 156 to 162. Proposed, waiting for his word: **section 26 of `docs/leads-visits-quotes.md`**, one talk, one entry (the same four parts by taps, written as one sentence by Arka; one Log button and one sheet in place of five places and three sheets; the lead page on the phone with nothing said twice: the name, Next action, the card Where it stands, three actions, Progress as a strip, then the Activity with one row for one entry), boards in `design/new-look/followup/`; and **section 4 of `docs/attendance-leave-and-live.md`**, the day on the map (the stops, each visit's trip as one line, one pin for the time picked; no ring for every position), board `design/new-look/live/DayMap.png`, with the live pin moving every few seconds. Noted for the next build: Remove on the PC's quote file (note 158), an executive never puts a visit on another executive (note 161), Plan a trip goes (note 162). Before it, 1 Dec, 11:47 pm (request R90): **"build the app now with all the things in the list"**. **Build 20 is built, merged and released** (contract `docs/build-20.md`, built on the branch `check/b20`): everything noted from note 101 to 151, section 25, leave, live location and the quote in the simple design, with one release at the end. The lead code is AG and a running number (AG1001 on), the letters a setting, found by the number alone. Every default still open is taken as approved. Built: the office pin, WhatsApp sends the PDF, My Day's day's work first, the hand pointer on the PC, remove or withdraw an option, the lead code, section 25 in the database and the app, leave (L: Ask for leave under More, Put on leave and the decisions on Attendance, On leave in the pickers, the cover from the morning) and the quote in the simple design (Q: Short is the two simple pages, version A or C, home or commercial; the contact on the quote; one ACDB & DCDB make; the cable metres; 1 m rods; the front page and the pages in Settings and under The PDF; JSW and hot-dip 15 years), the responsive pass (R: every phone screen drawn again 360 wide with the font at 115%, nothing cut) and **live location** (G: each tracked office phone runs a location service of its own at any hour, with Android's notice the whole time, not stopped by a swipe, back after a restart or an update, woken by a data push; a key made on the phone; a point every 10 minutes with the battery and the mocked flag; the stops; the phone check, a notice to him when a phone is not ready; after check-out only he sees the phones; Last seen as List and Map, a person's day with the dotted trail and the stops, live for him with his switch in Settings, Location, and the office phones as Ready or Fix). Database tests 1245 pass, the app's Check passes, the Android and Windows apps build. Off-grid stays Being built (it needs its own parts and steps). Merged into `main` 2 Dec at 3:36 am IST (7a88a33; a wording fix at 3:44 am, 04fbfe6) and released at 3:58 am as "Build 24" in the app; the Database workflow applied the eight migrations to `arka-test`; the demo data is loaded again; the test list is "Build 20: what to test" in `docs/testing-notes.md` (32 checks). Before it, 1 Dec, 11:32 pm (request R89), **decisions and design, no app code** (notes 147 to 151): the trail is one position every 10 minutes; **leave is approved** with its five defaults, Anjali's backup being him (`docs/attendance-leave-and-live.md`, section 1; built when he says so); office phones are tracked at any hour, and after check-out only he sees them; **the map screens are drawn in Sunlit and shown**: seven boards in `design/new-look/live/`, drawn by `design/new-look/leads/gen/b_live.py` and listed in `design/new-look/README.md` (Last seen with List and Map, his live map, one person live, a silent phone, the trail as the manager and the telecaller see it, his Settings with the one switch, the pin and its states, the PC); they wait for his word and are not on the canvas yet. Noted for the app: a lead code, proposed as L1042 (note 151). Before it, 1 Dec, 11:09 pm and 11:19 pm (request R88), **a solution, no code** ("don't code it yet, just find solutions for this"): live location as he set it, in `docs/attendance-leave-and-live.md`, section 2, rewritten (notes 142 to 146). His decisions: only the CEO sees live; one switch, Live location, in his Settings, off for now; nothing to switch in the staff's Arka (the team knows by company policy); it must work whenever he looks, also after Arka was swiped away; on a map, at no cost, fast and accurate; the telecaller, the manager and he keep the trail. The plan: the trail gets one position every 5 minutes (15 today); live is a right of its own (`location.live`) and runs only while his map is in front of him; a location service of its own with its restarts, a high-priority push that wakes it and a one-time setup of each office phone; what no app can beat (Force stop, location off, phone off) shows as Silent since with the reason; a stopgap with Google Maps Location sharing until the build. Six decisions with defaults; it waits for his word, the make and model of each office phone among them. Before it, 1 Dec, 10:56 pm (request R87): **section 25 of `docs/leads-visits-quotes.md` is approved and locked** ("I say yes to all"; note 139), with his change (a meeting that ended after 4 pm: the feedback call is due by 1 pm the next working day) and his rule that its screens carry no clutter (On the screens, in the section). Not built: only design since R74; it is built when he says so. He also asked about leave and live location: both are answered and **proposed, no code, in `docs/attendance-leave-and-live.md`** (notes 140 and 141): leave asked by the person or put by those who approve attendance, with cover from the morning; live location on demand for one person for a period, on top of the trail that already runs, at no extra money. They wait for his yes (five decisions each). Before it, 1 Dec, 10:40 pm (request R86), **a proposal, no code**: he asked what should happen after a visit (Anjali's call, the two of them working the lead, or calls only sometimes) and said he is not satisfied with asking Anjali to call and giving the lead back. The answer is section 25 of `docs/leads-visits-quotes.md` (note 138): a feedback call after every completed meeting; one owner with a brief made by Arka, not two owners; a cover call (the lead never changes hands) and Give up the lead in place of Hand back; six decisions with defaults. It waits for his word. Also: the hot-dip structure's warranty is 15 years for now, drawn on the quote (note 137). Before it, 1 Dec, 3:56 pm (request R85): **pages 1 and 2 of the simple quote are final for now** (note 133): page 1 in versions A and C, for a home and for a commercial site, and page 2; the whole design is written up in `design/new-look/README.md`, the last section (the project copy `claude/arka-design-notes.md` is older: read the repository). Still design only: the app's quote PDF follows it when he says so. Noted for the app, not built: Visit feedback, Anjali's call after every completed visit, in place of the Monday spot checks (note 134; a solution first), and the take the lead and help workflow, to be reworked with him (note 135). Page 3: the second rough sketch, after the SolarSquare brochure he shared, is `Sketch3.png` (note 136); it waits for his own points on installation and service and for a photo of a ZAM structure. Before it, 1 Dec, 3:45 pm (request R84): page 2 redrawn (`Simple2.png`; note 130): the payments as three soft tiles with their 3D pictures under the three columns of steps, no line under the title, shorter terms, the step cards untouched. The picture beside the kW is gone from the commercial front page; a home quote keeps the 3D home, to confirm (note 131). A rough sketch of page 3 is shown (`Sketch3.png`; note 132): the JSW ZAM structure and the stainless steel nuts and bolts with a photo each and what a low quote often has, then How we install and After we install; its "to confirm" lines are drafts, and it needs two photos and his own points for installation and service. Shown, waiting for his word. Before it, 1 Dec, 3:35 pm (request R83): the row "ACDB & DCDB" names one make, the quote's own (note 127); the cables' quantity can be the lengths typed, AC then DC (note 128); the commercial front page is drawn in both versions with no subsidy anywhere and the price as one figure on gold (`Commercial1.png`, `Commercial1-C.png`, `Commercial-versions.png`; note 129). Open for him: page 2 for a commercial site, and the GST shown apart or not. For the app, noted and not built: the make as a pick with a default and Add a make in Settings, the two cable length fields. Shown, waiting for his word. Before it, 1 Dec, 3:25 pm (request R82): he liked versions A and C of the front page; both are kept (`Simple1.png` is A, side by side; `Simple1-C.png` is C, the price inside the table; `Simple-versions.png` shows the two), B is dropped. The money words are a rule now (note 124): "You pay us" is the full price and the strongest figure; the net cost stays marked on gold but is named "Net cost after the subsidy" and is never the bigger figure, so nobody reads it as all he pays. On-grid and Residential are soft tags under the kW; in C the words sit under each figure (note 125). For the app, noted: the front page version is a default in Settings and a choice at the end of the quote form (note 126). Shown, waiting for his word. Before it, 1 Dec, 3:03 pm (request R81): the price and the warranty redrawn from scratch, small, three ways for his pick (`design/new-look/quote/simple/Simple-options.png`; A, side by side, is drawn as `Simple1.png`; note 122), in the Sunlit card's colours: forest #2E7D32, flat, gold for the net cost (the app's #1F6B3A of R79 was wrong; note 120; the app's own green differs from the card, note 123, his to decide). Before it, 1 Dec, 2:28 pm and 2:33 pm (requests R79 and R80): the quote in Sunlit's green as the app draws it, #1F6B3A (it had the logo's greens; note 120, Sunlit rule 2); the price kept simple and smaller, two big figures with plain words under them in one white card (a ring was drawn first and turned down: "not a pie chart"); the warranty redesigned as a plain row of years under its own caption (note 121); page 2's step cards back to their size before R77. Shown, waiting for his word. Before it, 1 Dec, 2:12 pm (request R78): the simple quote redrawn again: the strip under the price removed (he called it slop); the price redesigned as two big figures, You pay us and Your real cost on deep green, with the subsidy as a gold tag between them; "Residential" under the system type; the new logo, taken as S7 of the logo canvas (`design/stg-logo-s7.svg`), on both pages; Ready to book with the person picked in the quote form (the sales executive's picture, his name and number) or the office number. Notes 114 to 119 for the quote maker in the app (pages to rearrange and show, earthing GI or copper bonded at 1, 2 or 3 m, ACDB and DCDB makes in the form and in Settings, on-grid, hybrid or off-grid and residential or commercial in the form, the contact picker, the logo). Shown, waiting for his word; S7 to confirm; the page 3 flow (ZAM and SS) waits. Before it, 1 Dec, 12:35 pm (request R77): both pages of the simple quote redrawn after his notes: the table a little roomier; the warranty as one slim row of years; the price sum bigger and closing page 1, with one strip on when the subsidy comes; How you pay us as one bar of 35%, 50% and 15%, no amounts; Ready to book names the executive the lead is with and his number, else Anjali, 97626 69501 (note 112); the Keep ready line removed; "no AI slop" kept as a rule (note 113, section 9). Before it, 1 Dec, 12:12 pm (request R76): page 1 of the simple quote redrawn after his notes ("flat and a bit cluttered; keep the table and the warranty; a new, smart and simple way to show the price; the header too green and cluttered"): the table and the warranty band kept; the header without the green band (his name in big dark type and where he lives, the system's size beside the app's 3D house, no label and no chips); the price as one sum read in a second (You pay us, minus Subsidy you get back, equals Your real cost, the answer on deep green); more air between the blocks; page 2 unchanged. Before it, 1 Dec, 11:56 am (request R75): the simple quote redrawn after his notes: the step icons back on page 2, no Paperwork row, no warranty column (a gold band of big years instead), JSW as the structure's make, and contrast and depth (the deep green band, a green table head, the total on deep green, soft shadows). Before it, 1 Dec, 11:38 am and 11:45 am (request R74): **only design until he says otherwise**; everything else is noted, not built. The quote PDF is to be simple, with no pictures of ours: page 1 the customer, the parts as one table (the make first on every row) and the price as three plain lines; page 2 the six steps and how he pays; an optional page 3 on the ZAM and SS structure (a flow proposed, drawn after his yes); and "he can rearrange or remove pages of a quote" noted for later (notes 109 to 111). Drawn in `design/new-look/quote/simple` (generator `gen/qsimple.py`), shown, waiting for his word. Before it, 1 Dec, 10:41 am (request R73): the office pin, WhatsApp with the PDF, spot checks, the pointer, responsive screens, deleting a quote, the commercial quote, the front page (notes 101 to 108). The fixes for 101 to 104, and half of 106, were made on the branch `check/b20` before his "only design" message: **parked, not merged**, its checks green (both native builds). The front page went through three options (`design/new-look/quote/cover`), his pick of the Sunlit cover, then R74 asked for the simpler quote. Before it, 29 Nov, 4:02 pm (request R72): "Nahh, let's fix our Arka only for now: analyze and fix our Arka bugs, create mock data instead of the old one that goes with our new updated app, work on the workflow of the leads and whatever I have told; and the update from the app is not working". **Built as Build 19** (`docs/build-19.md`) and merged (f976c01), released as "Build 21": the update read through the server function `release` (the repository is private, so GitHub's public API answered 404 and no update was ever offered; it needs his step A, the signing key secrets, and step B, the token `RELEASES_TOKEN` with a Database run: `docs/ACCOUNTS.md` 6 and 6b); the rules of sections 23 and 24 in the database (no Connected under 20 seconds, the plan decides the step and only the CEO picks another, a replacement keeps its due day and counts as a move, typed site visits are notes, an office visit counts only with the office check-in, typed talks set the customer's day but do not close a lead); Can't today (the customer's day after a talk, my day is full once, waiting on our side, Hand back) and Hand back to Anjali (Take it, Try once) in place of Change and Help; Late with the team on Needs attention with Take back and Remind in place of the rescue help requests (the flood of note 95 fixed, the 8 rescue requests closed, one notice a day); shorter Leads rows (the name whole, the rating's picture, "2d late", the step in a few words) and My Day rows (the customer as the title, "32d late", chips that scroll); the CEO named Shravan; the scorecard counts hand backs; a new demo story for the new workflow. 1108 database tests; the Check workflow green with both native builds. Arka 2 waits (his words: fix Arka first). Before it, 29 Nov, 3:50 pm (request R71), **a proposal, no code**: Arka 2 is about the workflow, not the screens; the look stays Sunlit. `docs/arka-2-concept.md` rewritten: estimate first from the bill, the visit only to close, the customer acting on WhatsApp, signals, papers at the booking, attendance by the plan, in five builds (note 99). Before it, 29 Nov, 3:18 pm (request R70), **proposals, no code**: he said yes to section 23 and asked for a better next action, a simpler Help and a from-scratch concept. Section 24 of the solution (Arka plans, people report; Hand back to Anjali) and `docs/arka-2-concept.md` (the same engine, a new experience, in three builds), notes 96 to 98. Before it, 29 Nov, 3:01 pm (request R69), **solution only, no code**: his photos of Build 20; less clutter on the lists and the lead card, and five ways the next action can still be gamed, each with its fix: section 23 of `docs/leads-visits-quotes.md` (proposed), notes 93 to 95; a Build 20 bug, 8 rescue calls at once from the first run's catch-up, to fix. Before it, 29 Nov, 1:08 pm (request R68): "remove sun and all and go with c1 logo, now build the app with our agreed notes and terms for the leads", a quote straight from the Quotes tab, his panels (Waaree 585, 605, 615 W DCR; Adani 620 W DCR, 630 W non-DCR; Reliance 710 W non-DCR; Premier 600 and 620 W DCR) and inverters (Deye from his two lists, Havells 2 to 5 kW); he will check that the phone takes the update. Taken as his yes to sections 21 and 22 of the solution. **Built as Build 18** (`docs/build-18.md`) and merged at 2:21 pm: the tab bar fits its labels on button phones, the file folder for Jobs, the app icon a white letter A on green with no sun (asked to confirm that C1 without its sun is what he meant), only his panels and inverters offered (no prices), New quote on the Quotes page and the Quote desk, no PM Surya Ghar promise on a quote with no subsidy; the follow-up rules of section 21 in the database and the app (the due day stays and late counts from it; three ways to move and not reachable as a try; a typed No answer is a note; our silence never cools a lead; Not now and the customer's reasons need a conversation; the eight picks; Collect the booking; Late since on My Day; the rescue call; spot checks; the Monday scorecard; the numbers in Settings, Sales, and one switch `crm.follow_ups.on` that turns the rules off). 1083 database tests, the Check workflow green with both native builds. Moved to Build 19 to release now: Share to Arka for WhatsApp chats, device health, a backup for the Quote desk (rows 1 to 3 of section 22). Before it, 28 Nov, 5:35 to 6:01 pm (requests R61 to R67): the file folder for Jobs (no sun), the tab bar fix noted, three app icon concepts and two more like C (notes 90 to 92). Before it, 28 Nov, 5:16 pm (request R60), **answers, no code**: row 5 of section 22 corrected (Dr. Amit Kumar is a home connection with non-DCR panels; no tariff question on the call; with no subsidy the PDF still promises the PM Surya Ghar registration, to fix); who passes a follow-up on reviewed and kept as built, with one rule added to section 21 (passing on keeps the due day); for the next build, the new logo on the quote PDF and the hard hat for the Jobs tab (notes 87 to 90). Before it, 28 Nov, 4:39 pm (request R59), **a review and notes, no code**: what else the workflow needs, from the likely situations of using Arka. Walked role by role against the code; the answer and the R58 proposal are written down as sections 21 and 22 of `docs/leads-visits-quotes.md` (proposed, not approved), notes 85 and 86, and the project doc `claude/arka-follow-ups-and-gaps.md`. With his yes, rows 1 to 3 of section 22 (Share to Arka for chats, device health for the call log, a backup for the Quote desk) go into the build of section 21. Before it, 28 Nov, 3:51 pm (request R58), **a question, no code**: is the follow-up workflow right, can lazy staff exploit it, what should a follow-up hold, are two tasks (quote, technical survey) enough, and can today's app do it for everyone, Anjali included. Answered in the chat with a proposal, held in short in the R58 row of `docs/PLAN.md`: the shape is right and the date is the leak (moves without limit or contact, late counted from the moved date, our silence cooling the rating, typed calls counting like real ones, Not now with no conversation); five rules on the date, the escalation ladder with rescue calls and spot checks, a Monday scorecard, the record as the outcome and the next action with 8 picks, one new kind (Collect the booking), no free tasks. Written down as section 21 at R59; it waits for his word. Before it, 28 Nov, 10:44 am (request R57): the look is Sunlit; the logins listed with no passwords; Shravan's login (9000000001) reset with the workflow "Make or reset a login" (run 46111355942), the temporary password in that run, his own chosen at the next login, the run to be deleted. Before it, 27 Nov, 3:53 pm (request R56): the quote PDF for Dr. Amit Kumar (10 kW on-grid, commercial, ₹3,88,000, no subsidy) made outside Arka with the design generator and sent in the chat; Arka's quote defaults unchanged, his word asked on the warranties and "Havells and Polycab". Before it, 26 Nov, 5:23 pm (request R54): "great, now build this; do we have the PC version prepared too? Build both with these new features, code it and document it". Taken as his yes to sections 18 to 20 of the solution as changed by R53. **Built as Build 17 the same evening** (`docs/build-17.md`) and merged into `main` at 7:27 pm (6663b29), released at 8:12 pm as "Build 19" in the app with a fix to page 1 of the PDF, for him to test: the database (the product list with 25 makes, 125 models and 12 kits from Quote Maker v2.11 with his rules; both halves of the quote on one requirement line; the quote file number STG/Q/26-27/0124 with -B and Rev 2; `quote_issue` with what changed; Finish later and the R53 due times; 1033 database tests) and the app's new module `app/lib/modules/quotes` (guide: `MODULE.md`), on the phone and the PC: the quote file (cards on the phone; tabs over the builder with the PDF live beside it on the PC), the quote screen in two halves that saves itself (kept on the phone with no network), the part pickers and kits, Finish later, End the meeting's due tiles, the PDF drawn in the app (Short 3 pages, Full 5), Preview and Send on WhatsApp (the share sheet on the phone; on the PC the PDF in Documents, Arka Quotes, the message copied, the chat opened), Yes, sent, and Settings, Quote Maker with seven pages. At 6:16 pm (request R55) he asked whether the text should differ after the first quote: yes, four texts picked by Arka (the first quote, a changed quote Rev 2 with what changed, another option, the same quote again), all in Settings, Quote Maker. Checks green, with the Android and Windows builds; the test list is "Build 17: what to test" in `docs/testing-notes.md`. Left on the PC for a later pass: the builder in two columns, Compare A and B, the page pictures beside the live PDF. Before it, 26 Nov, 5:02 pm (request R53), **solution only, no code**: the office does not decide the inverter; the requirement and the quote were unclear at a visit and away from one; quote work kept by the executive with a due time, or sent to the office (24 hours by default, urgent such as 6 or 2 hours); off-grid switched off. The answer is section 20 of `docs/leads-visits-quotes.md`, "At a visit or not" (note 84): one form, whose top half is the requirement; the same screen from the lead page at a visit or not; at a visit the top half and the photos stay a must before End the meeting; who makes the quote: make it now, I finish it later (today 7 pm by default, tomorrow 12 pm, or a time he picks), the office makes it (24 hours by default, urgent 6 or 2 office hours); no part left to the office (the inverter follows the size, the type and the phase); off-grid greyed as Being built. Three new boards in the top row of the canvas page "Quote maker: draft", the first draft changed to match. It waits for his word, then the build. Before it, 26 Nov, 4:12 pm (request R52), **design and plan only, no code**: he set the earthing right (Boghi is the process of doing the earthing; the rod in it is GI or copper bonded), said he is Shravan Chaudhary (so the licence question is closed and the Quote Maker source is kept in `reference/quote-maker/`), said the office phones use WhatsApp Business, and asked for a draft of a smarter way to make a quote and to set it up, on the phone and the PC, with a good quote number for a customer who has several requirements. Products come day by day after a starting list; prices come later and are not planned now. Done and shown (note 83): the corrections; section 20 of `docs/leads-visits-quotes.md` (a quote is built on the PDF's own table, on one screen; every part picked, typed or left to the office; the customer's quote file with options and revisions; the number STG/Q/26-27/0124, then -B and Rev 2; products fed through four doors; the PDF live on the PC); nine boards on the canvas page "Quote maker: draft" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemaker), saved in `design/new-look/quotemaker/` and drawn by `design/new-look/leads/gen/b_quotemaker.py`. It waits for his word. Before it, 26 Nov, 3:46 pm (request R51), **read only, no code**: he attached the Quote Maker v2.11 source again. It is read and written into section 19 of `docs/leads-visits-quotes.md`, "What Quote Maker v2.11 has" and "What it changes in this plan": its quote form and must-fill lock, its dropdowns that take typing, its whole product list, Add brand and Add size, kits, its settings, calculations, two designs, the caption and Send on WhatsApp, its quote numbers. Two answers are read from it, to confirm (the widths are its 6-inch structure size; the structure warranty is 10 years for HDG and ZAM). Its licence names Shravan Chaudhary as the owner; he is the product owner (request R52). Before it, 26 Nov, 3:21 pm (request R50), **plan only, no code**: every quote makes its PDF in the new design, the short one by default (a quote setting), and Send on WhatsApp sends the PDF with the message filled in; the quotation app's dropdowns, brands and models come into Arka. The Quote Maker source from the first thread is gone, so the plan stands on its guide as read on 1 Nov and on what Arka already copied. The plan is section 19 of `docs/leads-visits-quotes.md` (note 82): one product list with brands and models in Settings, Quote Maker (later the inventory's item list); dropdowns that offer only what fits, with kits first; the PDF drawn by Arka; the WhatsApp message with blanks; sending in two stages (stage 1 with the build: the chat opens with the PDF and the message attached and he taps Send; stage 2 with the WhatsApp API: it goes by itself). It waits for his yes, and for the Quote Maker source, its settings export and screenshots of its product settings. Before it, 26 Nov, 1:57 pm (request R49), **design only, no app code**: he liked a part written as a bold line with its detail under it, and found the last page of the short quote cluttered. Page 2 of the short quote now writes every part that way (two columns: the part, what we fit). Page 3 holds four things in place of six: the six step cards, "How you pay us" as one band of three cells under the three columns of cards, one closing bar ("Ready to book?", Call, WhatsApp) whose lower strip names the four papers to keep ready, and the terms with the ways to pay as small print. The full quote is unchanged. On the canvas pages "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and "Quote PDF, short: hybrid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid); `design/new-look/README.md`, the last section; note 81. Before it, 26 Nov, 1:31 pm (request R48), **design only, no app code**, "one last change in the design": a sales executive picture; the short quote's table without a warranty column (the part, what we fit, its size and details), with the warranties in a band under it (panels, inverter, structure, a battery in a hybrid); ACDB and DCDB from Havells or Waaree; earthing as 3 pits with 2 m copper bonded rods; the line that named Shravan replaced by "A system is only as strong as its weakest part". And a rule for the build: every headline, make, size, earthing choice and warranty year on the PDF is a quote setting with a default, changeable in the quote form (solution, section 18, "What can be changed, and where"). On the canvas pages "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort), "Quote PDF, short: hybrid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid) and "Quote PDF"; `design/new-look/README.md`, the last section; note 80. Before it, 26 Nov, 1:15 pm (request R47), **design only, no app code**: he said everything else seems fine, and changed one page: page 2 of the short quote is now one plain table (the part, what we fit, the warranty) with no description, for on-grid and for hybrid. The warranty of a part is filled in the quote form and the PDF prints what the form holds; the samples show "from the quote form" where it is empty. The full quote keeps its reasons. On the canvas pages "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and "Quote PDF, short: hybrid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid); `design/new-look/README.md`, the last section; note 79. Before it, 26 Nov, 12:40 pm (request R46), **design only, no app code**: Bharat set what ST Green fits, and the quote PDF now says it: Deye by default (on-grid and hybrid), the structure by the customer's choice (ZAM width 160 mm, HDG width 150 mm, Pre-GI), Havells or Polycab pure copper cable by size (4, 6 or 10 sq mm); each part says why this make or material, not what it does. The short quote is drawn for on-grid and for hybrid with a battery, three pages each (page 1 without "What you get"; page 3 with the six steps as in the full quote and the three payments under them); the full quote has no units graph; a seventh part picture, the battery. On the canvas pages "Quote PDF", "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort), "Quote PDF, short: hybrid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid) and "Quote PDF: options and the style"; `design/new-look/quote/`; `design/new-look/README.md`, the last section; the rules are in the solution, section 18, Part 3; note 78. Before it, 26 Nov, 12:06 pm (request R45), **design only, no app code**: six new pictures for the parts of a system (panel, structure, cable, inverter, protection box, earthing; they wait for his yes before joining the app's set); page 2 of the quote as four cards and as a table; a short quote of 3 pages that also says why ST Green (every part, chosen by Shravan, with no vendor named); and the look named **Sunlit**. On the canvas pages "Quote PDF", "Quote PDF, short" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and "Quote PDF: options and the style" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemore), and in `design/new-look/quote/`; `design/new-look/README.md`, the last section; note 77. Before it, 26 Nov, 11:27 am (request R44): "first let's design the pdf". The look of the quote PDF is drawn and shown, **design only, no app code**: five A4 pages in ST Green's brand (the offer, the system, the savings, price and payment, next steps and terms) on the canvas page "Quote PDF" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quote) and in `design/new-look/quote/` with a sample PDF and its generator; the table is the last section of `design/new-look/README.md`; note 76. It waits for his word. Before it, 26 Nov, 12:24 am (request R41): finish every job agreed for leads and quotes, looks and features, apart from WhatsApp and the price calculator, then push into `main`. Done and **merged into `main` at 1:32 am (f7d0bc7)**: the follow-ups after a quote by the rating; the office quote as a request; the meeting's bill, Urgent and who sends; Leave by; Book the visit again; no photos in Progress; the Location line in Add a lead and the first call; Open in Maps; Share to Arka asks which lead; Settings for the quote days and the far distance; the pictures and the Won moment; the board pass of Home, the Leads list (phone and Windows) and More. The list is in the R41 row of `docs/PLAN.md`; the checks are 18 to 32 in `docs/testing-notes.md` |
| Waiting for | SuryaX (R94): the secrets SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in the suryax repository (the same values as in this one), then his test of SuryaX 6.0 with his login, and the switch Use SuryaX on each person who should use it (People, the person); his "A" or "A later" for a PDF link on the lead (the PDF in Drive through the drive function). His word on the proposals of 3 Dec (R93), and three answers: is a live pin that moves once a minute too slow (as read) or what he wants; does Outside work stay as a plain list once Plan a trip goes; a photo of Remove on the PC's quote file as he saw it. The rest of his test of Build 20 ("Build 20: what to test", checks 1 to 32), starting with the setup of each office phone (check 25) and two working days of live location on them before it is relied on; the make and model of each office phone (R89). His step B for the update (`docs/ACCOUNTS.md`, 6b): the fine-grained token `RELEASES_TOKEN` (Contents read-only on `ark`) as a repository secret, then a Database run. On 2 Dec the server still had none, so Arka cannot offer an update by itself and each build is installed by hand; step A is done (every build since "Build 22" carries the ST Green key, so a build installs over the last one). His test of Build 19 ("Build 19: what to test", checks 1 to 16). Whether to hide the Jobs sample tasks from My Day while Jobs are on hold. His word on Arka 2 as a workflow (R71), later. His test of Build 18 ("Build 18: what to test", checks 1 to 16; check 6 and 13 are replaced by Build 19). Whether the app icon is right (C1 without its sun, R68). That the new logo for the quote PDF is S7 of the logo canvas, as taken from his words on 1 Dec (R78, notes 89 and 119). Whether the quote defaults take R56's warranties and "Havells and Polycab". That Shravan's login works and the reset run is deleted (R57). Bharat's test of Build 17 (checks 1 to 14 of "Build 17: what to test") and of Build 16 (checks 1 to 32). Quote Maker's last quote number of this year, to set in Settings, Quote Maker, Quote numbers (the files start at 0101 until then). The kit prices (Q4) and the WhatsApp updates number with Meta's verification (Q5, sending by itself). Products day by day: Quote Maker's whole list is in; he adds the rest with Paste a list. Still open from the design rounds: his own reason for Deye for the full quote, the battery makes and sizes for a hybrid, his yes on the eight new part pictures for the app's set, the name Sunlit. Before a public release, Meta's official WhatsApp icon in place of the one he attached |
| Next step | His word on the two proposals of 3 Dec (R93): section 26 of `docs/leads-visits-quotes.md` with its six decisions, and section 4 of `docs/attendance-leave-and-live.md` with its four. After his yes, the next build takes them together with what is noted: the remark guide in the app, editable in Settings (note 153; the starting text is `docs/remark-guide.md`; the Template button of note 152 is replaced by the four fields if he agrees), the map's zoom (154), the trip and the meeting only by the visit's executive (155), Remove on the PC's quote file (158), Cannot go back to the office (161), Plan a trip removed (162). Fixes go on a new branch with their checks, then one release. Nothing is built until he says so |
| GitHub | The workflows run: every build since "Build 22" carries the ST Green key, and the demo data loads by hand ("Load demo data (test database only)"). Not done: the update token (step B) and the Drive test (no Drive secrets yet) |

**Scope since 24 Nov:** leads, quotes, inventory and attendance, everything but Jobs. **Jobs are on
hold**: they stay as they are in Build 15, and nothing in the Jobs module, its screens or its functions
changes unless Bharat asks. What waits for Jobs is listed in `docs/PLAN.md`, section 4.

**The order:** the solution (approved and locked 24 Nov); Step 1, the leads (Build 16); Step 2, the
quotes and the technical survey (Build 17); then inventory and attendance, once he gives the
requirements. Push notifications (Firebase set up 14 Nov) are part of Step 1.

**Waiting on Bharat** (full list with dates: `docs/PLAN.md`, section 5): before a public release, Meta's
official WhatsApp icon; the
WhatsApp updates number and Meta's verification (now also needed for the customer's code); the price list
(needed for Step 2); testing Build 15; the Drive connection; the signing key; the website form and
Make.com; Agentive and domain access. The Jobs questions (the loan process, the DVVNL point, the Torrent
survey timing) wait with Jobs.

## 2. The product

**Arka** (Sanskrit for the sun) is ST Green Energy's staff app: Android on the office phones, Windows in
the office, and two web pages for customers with no login (a quote page before booking, a tracking page
after). It runs the business from the first enquiry to the fifth year of service. ST Green is a rooftop
solar installer in Agra working under the PM Surya Ghar scheme, with two DISCOMs: Torrent Power and DVVNL.

- **Goal:** after the token the business runs without anyone chasing people, and the customer always knows
  where the job stands without calling. Since 31 Oct the sales CRM is in too, so one customer record runs
  from the first call to the warranty and nothing is typed twice.
- **Size:** about 20 bookings and 300 to 500 leads a month, residential and commercial, with 10+ years of
  jobs kept.
- **Cost:** under ₹100 a month now, about ₹300 after 2 years; Make.com greetings ₹300 to ₹500 a month;
  Google Play $25 once.

**People and roles in the app**

| Person | Role |
| --- | --- |
| Shravan | CEO: everything, including permissions, logins, cancellations and refunds |
| Sonveer | Founder: sees everything, read only; approves attendance |
| Mukesh | Operations manager: all of Jobs and the job money; no leads, permissions or cancel decisions |
| Anjali | Telecaller: every new lead lands with her; can watch Aryan's and Gaurav's leads and tasks |
| Aryan, Gaurav | Sales executives: visits, quotes, collections, and bank work until a bank coordinator joins |
| Akansha | Document coordinator: portal, agreement, feasibility, DCR, JCR, subsidy; gives tasks and plans trips |
| Pankaj | Inventory manager and all DISCOM work: stamps, corrections, estimates, switch-on, handover, AMC, installation check |
| Saurav, Vishal, one more | Installers; the installation lead is picked for each job |

Staff use Android office phones only. Bharat Tyagi runs this app project for ST Green and decides what is
built.

**The process in the app**

- **Leads:** 6 stages (New, Contacted, Survey booked, Survey done, Quote sent, Won). A lead can also end as
  Nurture, Lost or Disqualified. The rework of the rating, the stage display and the visit is approved in
  `docs/leads-visits-quotes.md` (24 Nov) and built in Step 1.
- **Jobs:** 9 stages (Booking, Registration, DISCOM approval, Payment, Installation, Net meter, Solar ON,
  Subsidy, Service). Every step is Do, Check or Ask and has one owner.
- **Torrent:** name correction or load enhancement only after the token, after the portal registration and
  before the agreement. At the net meter stage: the Torrent survey, the estimate 4 to 5 days later, the
  meter 4 to 5 days after payment, switch-on, the JCR (made by Akansha, submitted by Pankaj), the last 15%,
  then the handover with the warranty cards. Subsidy: the redeem is checked a week after the JCR, the
  central credit is due 15 to 20 days after the redeem, the UP subsidy is checked 75 days after that.
- **DVVNL:** no estimate and no survey. A 10-document file is signed by the JE of the customer's
  subdivision and submitted at the Kamla Nagar division office; the redeem is checked 15 days later.
- **Loan jobs:** JanSamarth application, a 12-document bank file, branch visits that end in Pending, Bank
  asked for something, Approved or Rejected, then 70% and the last 30% after the WCR. Bharat says this part
  is incomplete or partly wrong and will correct it; Build 15 keeps the defaults.
- **Money:** a receipts ledger (Booking amount, Advance, Margin money, Loan disbursement 1 and 2,
  Milestone, Variation). Own funds pay 35 / 50 / 15, with the token taken off the 35%. Loan jobs: the
  token, the bank amount (about ₹1,79,000 on 3 kW) and the balance before dispatch. Cheques are tracked hand
  to hand. Arka makes receipts only for money actually received, never one for the bank alone.

## 3. What Build 15 has

All checks passed at the release: 836 database tests, 363 app tests and 168 screen pictures.

- **Platform:** phone-number logins, forgot password, People (add, archive, delete), the roles editor with
  rights, several roles per person, profile photos; the CEO, Founder and Operations manager roles; the
  rights "View everything (read only)" and "Give tasks and plan trips"; selfie check-in and check-out, late
  after 10:10, the office pin, attendance approvals; the Customers list and page; the location trail for
  tracked staff as stops, deleted after 7 days; offline field work with a send queue; one-tap updates; live
  updates on every device; the Today feed; Needs attention with a leads side and a jobs side; the server
  functions `drive` (the test), `lead-intake` (off until the website form) and `retention` (erases lost
  leads' documents after 12 months).
- **Leads:** work queues; the lead page with the next action first; calls from Arka matched to the phone's
  call log (never recorded); the outcome sheet after every call; one Log button with the type first; the
  duplicate check card; cadences and time limits in Settings; Ask Anjali to help; Give to; visits Tentative
  or Confirmed; a technical check that never blocks the quote; requirement lines; the 3-step quote flow with
  numbers like Q-0118, Q-0118 B and Q-0118 R2; attached PDFs; quote validity; leave cover; the bill photo
  before booking; Anjali's status card with Pass a message.
- **Jobs and money:** list and board; the job page; owner-only ticking; closing a stage from the top; Not
  applicable with a reason; proof to finish a step, a confirm sheet, a 10-second undo, reopen with a reason,
  step history; the Torrent, DVVNL and loan steps; a next check date on every outside wait; issues that hold
  a step; Give to with a one-tap reason; Outside work by place with Plan a trip; the job team and the
  installation lead pick; Add a running job at its stage; installation day with its check and approval; the
  dispatch list and serials (typed for now); documents received, verified or rejected; collections,
  cheques, receipts with reversal and a PDF, the loan track, cancel and refund, service tickets.

## 4. Not built yet

| Sprint | Left |
| --- | --- |
| 3b CRM | Guided site survey on the phone (its database part exists); Make.com greeting; Agentive call logs; website and Meta leads arriving by themselves; the Windows pages Visits (survey board), Quotes (quote queue), Sales team and Calls |
| 3c Operations | The +1, +3 and +7 day escalations; photos, the document scanner and the serial camera (they need Drive); the Windows pages DISCOM desk and Serials and dispatch |
| 3d Money and customers | WhatsApp updates (they need the updates number and Meta); the customer tracking page; the Windows pages Money and Bank desk |
| 3e Owner and import | Dashboards with the funnel; attendance reports and Excel export; nightly backups; old leads typed in |
| 3f Quote Maker | Quote Maker v2.11 inside Arka; the quote at the site (needs the locked price list) |
| Later | Push notifications (planned for Build 16); installation calendar; sounds; inventory; warranty claims; washing visits; the Roof Planner link |
| After | Pilot: 2 weeks with 5 new jobs and all running ones. Go-live: 1 week, with training for each role |

The eight Windows pages named above open a "being built" page today; the list is `beingBuiltPages` in
`app/lib/core/ui/being_built.dart`. The phone already has its own versions of visits, quotes and calls on
the lead page and in My Day.

Since 24 Nov the order is set by `docs/PLAN.md`, sections 3 and 4: from this table Step 1 takes push
notifications; Step 2 takes the guided site survey (as the technical survey), the Quote Maker, the quote
at the site and the Windows pages Visits and Quotes. Every Jobs row (3c, the Jobs part of 3d, the
installation calendar) is on hold.

## 5. The new UI (approved 23 Nov for Build 16)

On 14 Nov Bharat said the whole app feels like a side project. A polish was drawn the same day, and on
23 Nov he approved it for the next build. Since 24 Nov Jobs are on hold: the look's rules and shared
pieces go into Build 16 with the Leads screens, while the Jobs boards (JobPicture, Main, JobPage,
JobsWindows) stay approved and wait. Until then the Jobs screens keep their Build 15 layout and take only
the new colours and type that come with the shared pieces (decision 10 of the solution, approved 24 Nov).

- **Boards:** the canvas "Arka UI polish: jobs and the product look"
  (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a, slug c664e488-c109-4a8d-b6b0-8b8d59a9f199), and the
  same files in `design/new-look/`: JobPicture, Look, JobsToday (Build 15 as it is), Main (Jobs on the
  phone), JobPage, Home (sales executive), JobsWindows. Checked on 23 Nov: unchanged since 14 Nov.
- **The job's picture:** a ring of 9 segments, one per stage. Done stages are green, the current stage takes
  its status colour, the rest are gray. The kW sits in the middle, the house photo later. People keep their
  initials, so a person and a job never look alike.
- **A job row:** line 1 is the name and one age text ("3 days late", "Day 6 of 15"); line 2 is whose move
  and what is pending ("Pankaj · Make the DVVNL file"). Jobs are grouped by whose move: our move and late,
  waiting on the customer, an outside office over its time, in time. Stage and Person are the other views.
- **The look:** one green, `#1F6B3A`, for the main button and links; every other colour is a status and
  always comes with words. Inter in six sizes (28, 22, 16, 14, 12.5 and 12 in capitals), numbers that line
  up. One card style: white, hairline `#E2E5DF`, corners 14 to 16, no shadow. Ground `#F4F5F2`, ink
  `#14201A`, quiet text `#5E6A62`. Space in steps of 4. One summary strip instead of number tiles. One main
  button per screen. Controls 44 high on the phone and 36 to 40 on Windows. Icons: since 25 Nov every icon is a picture from the 3D set
  (below); only arrows, a tick in text and the glyph on a filled button are plain lines. One exception since 25 Nov (R35): WhatsApp buttons carry WhatsApp's own official icon, unchanged.
- **Statuses:** we are late `#D93025` (text `#B42318`); on the customer `#C77700` (text `#8A5300`); an
  office over its time `#2F6FDE` (text `#1E4FA8`); waiting in time `#6F7B74` (text `#48524B`); on track
  `#2E8B4E` (text `#1B6B38`).
- **How to apply it:** render the boards to PNG first, for `tool/compare.py`. Then the tokens and components
  in `app/lib/core/ui` (and `UI.md`), then the drawn screens to their boards (since 24 Nov: Home and the
  Leads boards first, the Jobs boards when Jobs come back), then every other screen by the rules. A screen
  whose layout changes beyond the rules gets a board first, approved by Bharat.
- **What it replaces:** the colours, tiles and type of `design/css/arka-ui.css` and of the 1 Nov boards.
  The 1 Nov boards still give the layout and content of the screens that were not redrawn.

### Leads in the new look (approved and locked 24 Nov)

On 24 Nov Bharat asked for the Leads section to be polished like a finished product from a company, with
the best apps as reference, and then the screens outside Leads; UI only (request R24). Ten boards were
drawn in the approved look. The same afternoon he said all of it is good except how the stages are shown
(request R25, note 50). The stage card and the 6-segment ring are replaced by Progress and a ring of 4
parts (`docs/leads-visits-quotes.md`, section 3), which he approved at 3:58 pm with the whole solution
(request R26). They are redrawn at the start of Step 1. The boards as drawn are locked: change them only
for what the solution says, or after his yes.

- **Boards:** the same canvas, page "Leads and the rest"
  (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-leads), and `design/new-look/leads/` (HTML, PNG
  and the generator that draws them; `design/new-look/README.md` has the table). Phone: LeadsQueue,
  LeadPage, LeadDetails, CallOutcome, AddLead. Windows: LeadsWindows (list), LeadsPipeline (one column per
  stage), LeadPageWindows. Outside Leads: MyDay, More.
- **The lead's picture (redrawn 25 Nov, Part A):** a ring of 4 parts (Contact, Site visit, Quote, Booking),
  each lit by its own fact, the Progress card, and the rating as a word with its picture (Hot, Warm, Cold).
  The 6-part ring and the score dots are gone from every Leads board.
- **The queue:** one "Up next" card on top (the most urgent lead, the only green button), then two-line
  rows in groups (Due now, Later today): the name, the score and when it is due; then the action and its
  context, with the payment way on the right where it is known (decision 81 kept). The views are one row
  of chips that scrolls sideways; the chosen chip is dark ink.
- **The lead page:** like the job page. The first card says whose move, what and by when, with the one
  main button; then the quick actions (WhatsApp, Log, Visit, Quote), the stage card and four tabs. Activity
  is a timeline on a rail with plain line icons; tries that were not answered are folded into one quiet
  row; a call found in the call log shows a green check.
- **After a call:** one sheet. Result as tiles, "What she said" as tiles, an optional note, the proposed
  next follow-up, one Save.
- **Windows:** the list is one table under a count strip (late, our move today, on the customer, another
  day). The pipeline shows a card per lead under its stage, with the due text and the owner's initials.
  The lead page puts the activity on the left and the facts on the right.
- **Numbers:** tabular figures only on numbers (times, dues, money, counts). On a whole screen they widen
  the hyphen in words such as "Follow-up" with Inter. In Flutter: `FontFeature.tabularFigures()` only in
  the numeric text styles.
- **Where the patterns come from** (patterns only, nothing copied): Pipedrive's phone view that opens on
  the day's most pressing items; Close's call queue and its logged call outcomes; Attio's record page with
  a quiet timeline; Linear's 2026 refresh (less visual noise, fewer separators); HubSpot's call outcomes.
- **Not drawn yet:** the Log sheet, the Quotes tab, booking a visit, Needs attention, check-in, and the
  other Windows pages. They follow the same pieces; draw a board only where the layout changes.
- **The small drawings (approved 24 Nov):** five drawings and three marks in one style, as SVG files in
  `design/new-look/art/`, with the sheet `Art.png`; on the canvas the board "The small drawings and
  marks". Used only at empty lists and at moments; emojis stay out of the app's screens (solution,
  section 14).
- **The app icon and the 3D pictures (25 Nov, request R32):** the official app icon is the ST Green roof
  with its solar panel and the sun, redrawn as a vector from logo sheet 11A (canvas "ST Green Logo
  Concepts", https://claude.ai/artifact/4CEmQVaz98UVBvcevFZk7H). A set of 51 small pictures in the same
  glossy 3D finish is approved (R34) and is every icon and drawing in the app: tab bar, quick actions,
  menus, rows, the timeline, the moments, and the rating (flame, sun, snow ball beside the word). Only
  arrows, a tick in text and the glyph on a filled button stay plain lines. All Leads boards on the canvas
  are redrawn with them. Files and rules: `design/new-look/art3d/` and `design/new-look/README.md`.
- **Sketches approved in the chat (24 Nov):** the Progress card, the visit bar, the visit row, Ask once
  and the first call form were shown to Bharat as rough sketches in the chat. Since 25 Nov they are boards
  (Step 1, Part A): the canvas page "Step 1: new screens" and `design/new-look/README.md`, section "Step 1,
  Part A".
- **To change a board:** change `design/new-look/leads/gen/`, rebuild, send to the canvas, copy the
  files back into `design/new-look/leads/` (the drawings: `b_art.py`, into `design/new-look/art/`). Read
  the live `canvas.json` first: people move boards by hand.
- **The quote PDF (request R44, shown 26 Nov):** its pages are on the canvas page "Quote PDF" and in
  `design/new-look/quote/`; `gen/qbuild.py` makes the previews, the sample PDF and the boards from
  `gen/qpages.py` and the sums in `gen/qdata.py`. It uses ST Green's brand (the logo, Poppins), not the
  app's look. Since R45 there is also a short quote of three pages, page 2 as a table, and new part
  pictures in `gen/qart.py` that wait for his yes (eight: seven parts and the sales executive). Since R46 the short quote is
  drawn for on-grid and for hybrid (`qdata.use` picks the sample), the parts follow Bharat's rules in
  `gen/qdata.py` (Deye, the structure by choice with its width, the cable by size), every part says why this
  make or material, and page 3 of the full quote has no units graph. `gen/qbuild.py pdf` makes three PDFs.
  Since R47 page 2 of the short quote is a plain table with no description, and the warranty of a part comes
  from the quote form. The part pictures use no see-through strokes: some PDF viewers draw them wrong.
  Since R48 the short quote's table has no warranty column and the warranties stand in a band under it; the
  headlines and every make, size and warranty year are held as settings in `gen/qdata.py` (`WORDS` and the
  rules beside it), as the app will hold them in the quote settings; `executive` is the sales executive's picture.
  Since R49 the short quote writes each part as a bold line with its detail under it (`fit` and `fit_detail` in
  `parts()`), and its last page is four things: the step cards (`steps_grid(True)`), the payments as one band
  (`pay_band()`), one closing bar with the papers to keep ready, and the terms as small print. After a PDF
  build, draw every page in two engines (pdfium and Poppler) and compare: the pages must match.
- **The look is named Sunlit (26 Nov, request R45).** Bharat asks for designs by this name. Its five rules are
  in `design/new-look/README.md`, section "Sunlit", and on the board `Sunlit`: pictures lit from the top
  left, the logo's colours, calm white cards, big figures with plain words, one job at a time.

## 6. Accounts and setup

| Item | State |
| --- | --- |
| App Google account `developerstgreen@gmail.com` | Done; it owns GitHub, Supabase, Firebase and the Drive |
| GitHub `shravanships2/ark` (private) | Done; connected to Claude |
| Supabase test database `arka-test`, Mumbai | Done; its keys are repository secrets |
| Firebase | Done 14 Nov: secrets `FIREBASE_GOOGLE_SERVICES_JSON` and `FIREBASE_SERVICE_ACCOUNT_JSON`; nothing reads them yet |
| Android signing key | Not done: run "Make the Android signing key" once (`docs/ACCOUNTS.md`, section 6) |
| Google Drive | Not done: the steps are in `docs/ACCOUNTS.md`, section 7 |
| Lead intake token, Make.com, Agentive Telephony API, WhatsApp updates SIM and Meta, domain DNS, Play Console | Not done |

The package name is `in.stgreenenergy.arka`; it cannot change once the app is on the Play Store. The
customer pages are planned on Cloudflare Pages at track.stgreenenergy.in. Test logins on `arka-test` are
the phone numbers 9000000001 to 9000000008; passwords are never written down: the CEO resets one in More,
People, or the "Make or reset a login" workflow does.

## 7. Where everything lives

**In the repository**

| Path | What |
| --- | --- |
| `CLAUDE.md` | The rules for working in the code |
| `docs/HANDOVER.md`, `docs/PLAN.md` | This file; the plan and the request log |
| `docs/testing-notes.md` | Every requirement from Bharat's checks (notes 1 to 151) and the test lists of Builds 14 to 20 |
| `docs/leads-visits-quotes.md` | The solution for the lead rating, Progress, the visit, quotes and the technical survey (sections 1 to 17 approved and locked: 1 to 15 on 24 Nov, 16 and 17 on 25 Nov; sections 18 to 20, Quote Maker inside Arka with its product list, PDF and WhatsApp sending, and making a quote with the quote file and the quote number, approved 26 Nov at 5:23 pm (request R54) and built in Build 17; sections 21 and 22, follow-ups that cannot be gamed and the gaps found walking the workflow, proposed 28 Nov at requests R58 and R59; sections 23 to 25 built in Builds 19 and 20; **section 26, one talk, one entry: the follow-up record, the one Log sheet and the lead page on the phone, proposed 3 Dec at request R93**): the spec for Steps 1 and 2 |
| `docs/attendance-leave-and-live.md` | Attendance: leave (approved 1 Dec, request R89) and live location (requests R88 and R89: the trail every 10 minutes for those who see attendance, live for the CEO only with one switch in his Settings, office phones at any hour, working after a swipe; its screens drawn in `design/new-look/live/`), both built in Build 20; **section 4, the day on the map without a ring for every position and a live pin every few seconds, proposed 3 Dec at request R93**. Section 25 of `docs/leads-visits-quotes.md` (the feedback call after a visit, one owner, cover calls), approved and locked since 1 Dec, is built in Build 20 too |
| `docs/build-20.md` | The contract of Build 20 (request R90): every piece on the list, its state, what is not in it |
| `docs/build-17.md` | The contract of Build 17, the quote maker: the engineering choices, the pieces Q2a, Q1 and Q3, what is left on the PC |
| `docs/build-16.md`, `docs/build-15.md`, `docs/build-14.md` | The build contracts before it; their rules still hold |
| `docs/build-15-status.md` | How Build 15 was built and released (history) |
| `docs/ACCOUNTS.md` | Accounts, secrets, the first login, the signing key, the Drive steps |
| `supabase/SCHEMA.md` | The database contract: tables, functions, error codes |
| `app/lib/core/ui/UI.md` | The design system in Flutter |
| `app/lib/modules/<name>/MODULE.md` | Each module's guide; the quote maker is `app/lib/modules/quotes` (Build 17) |
| `design/README.md`, `design/boards/` | The 1 Nov boards: the layout reference |
| `design/new-look/` | The new UI boards, approved 23 Nov; `leads/` holds the Leads boards, approved 24 Nov (the stage card and the ring on them are redrawn as Progress in Step 1); `art/` holds the small drawings and marks; `art3d/` holds the official app icon and the approved set of 51 3D pictures; `quote/` holds the look of the quote PDF (shown 26 Nov, requests R44 to R49: the five pages, the short quote of three for on-grid and for hybrid, page 2 as a table, eight new pictures (seven parts and the sales executive), the Sunlit card, three sample PDFs, the generator); `quotemaker/` holds the quote maker draft (shown 26 Nov, requests R52 and R53: twelve boards for the phone and the PC, drawn by `leads/gen/b_quotemaker.py`); `live/` holds the map boards (1 Dec, R89) and the day on the map (3 Dec, R93); `followup/` holds the boards of section 26, one talk, one entry (3 Dec, R93, drawn by `leads/gen/b_followup.py`); the README lists the approved sketches still to draw as boards |

**In claude.ai**

- Product draft v2, the master spec with 101 decisions: https://claude.ai/artifact/GETLtEN6HWSGm3uXrrM7Td
- Leads rework proposal, approved 2 Nov: https://claude.ai/artifact/WJP2v8Hy6UP1EkexN2Sz3t
- Screens canvas, the 47 boards of 1 Nov: https://claude.ai/artifact/JuJPUC6mG4APiUpZVouWjr
- UI polish canvas, the new UI: https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a (its newest page, "Quote
  maker: draft", is the first draft of request R52)
- Quote Maker v2.11 source: attached in the chat on 26 Nov, 3:46 pm, and kept in the repository since request R52 as
  `reference/quote-maker/stg-quote-maker-source-2.11.0.tgz`, with a note on how to read it. What it has is in section
  19 of the solution.
- The first planning thread (22 Oct to 23 Nov): https://claude.ai/chat/6005bd86-96d3-4514-841b-f1b71ee129c7
- Project docs: `claude/arka-handover.md` and `claude/arka-plan-and-requests.md` (copies of this file and
  `docs/PLAN.md`); `claude/arka-leads-visits-quotes.md` (a copy of the solution); `claude/arka-follow-ups-and-gaps.md` (its sections 21 and 22, proposed 28 Nov);
  `claude/arka-follow-up-record-and-day-map.md` (its section 26 and section 4 of the live location doc, proposed 3 Dec);
  `claude/arka-design-notes.md` (a copy of `design/new-look/README.md`: the boards, the drawings, the
  approved sketches and the quote PDF);
  `claude/arka-testing-notes.md` (a copy of `docs/testing-notes.md` as of 26 Nov, notes 1 to 84, before the
  Build 17 test list: read the newer notes and lists in the repository), `claude/arka-build-20-test-list.md` (a
  copy of "Build 20: what to test", 2 Dec),
  `claude/build-15-status.md` and `claude/arka-drive-connection.md` (copies of repository docs); `claude/app-draft-v2.md` and
  `claude/leads-rework-proposal.md` (exports of the claude.ai docs); `backend-app-notes.md` (the v1 spec of
  22 Oct); `Backend Planner.txt` (the staff's process); `Backend planner 2.txt` (SuryaHub's customer
  messages); `claude/savera-accounts-setup.md` (old, replaced by `docs/ACCOUNTS.md`).

## 8. Rules that hold

- English only, app text and customer messages included. No em or en dashes anywhere: app text, code,
  comments, SQL, docs and commit messages.
- Bharat's words describe the problem, not the spec: answer with an engineered solution in proper solar,
  banking and CRM terms, never his phrasing copied.
- The database enforces every rule; the app calls its functions. Screens are built from `core/ui` and match
  their boards.
- Follow the sprint plan in order and propose big changes before building them.
- Every build ends with one release and a test list: what to check, as which login.
- Passwords and keys never go into a chat, a doc or the code.
- Jobs are on hold since 24 Nov 2026: change nothing in Jobs unless Bharat asks.
- A big change is written as a solution first, with no code, and built only after Bharat's yes.
- What Bharat locked stays as it is. New UI or behaviour is proposed only where it is needed, in a few
  lines with the reason, and built after his yes.

## 9. Lessons learned

- **Sunlit's green is the Sunlit card's forest, #2E7D32 (1 Dec, requests R79 and R81).** Take a colour from the card
  (`design/new-look/quote/Sunlit.png`), not from memory and not from the app's tokens: the app's `tint` is #1F6B3A, a
  different green. Flat, no gradients; gold for the one figure that matters. And when a part has been turned down
  twice, draw two or three different ways and let him pick, as with the covers.
- **No AI slop (Bharat, 1 Dec, requests R74 to R77, note 113).** Every element of a design or a doc must carry
  something the reader needs. He called these slop: a Paperwork row in a parts table (a service, not a part), the
  price written as bill lines with "Less:", a coloured band with a label and chips over the customer's name, a Keep
  ready list of papers on the quote, a strip under the price with a bank picture and a sentence, and flat drawings of
  our own. What he kept: plain tables with the make first,
  big figures with plain words, the price as one sum, the app's approved 3D pictures where they mean something.
- **The first screens were built with plain Material widgets** and Bharat called them "a school project".
  Since then every screen is built from `core/ui` and compared with its board before he sees it.
- **Literal readings get corrected:** "don't take my words seriously, use proper terms, build a solution".
- **Jumping ahead of the sprint plan** (into 3b and 3c during 3a, on 1 to 2 Nov) was stopped by Bharat: go
  in order, check by check, with a test table per sprint.
- **Seven parallel sub-agents** in Build 15 used the whole usage limit and all stopped half done. Work on one
  piece at a time and commit often.
- **One release per build**, not several small ones (Bharat, 13 Nov).
- **A screen that shows the PDF draws the real page, small.** The quote maker boards read the same rows and
  pages as the PDF design (`quote/gen`), so the two cannot drift apart. And a number with a hyphen is not set
  in tabular figures: they stretch the hyphen into a dash.
- **A file shared in a chat goes with its session.** The Quote Maker source attached in the first thread
  (1 Nov) could not be found on 26 Nov. A file that matters goes into the repository, or a private repository
  of its own, the day it arrives, with Bharat's OK, and its author's where a licence asks for it. Quote Maker's
  licence does; its author is the product owner himself (request R52), and the source is now in `reference/`.
