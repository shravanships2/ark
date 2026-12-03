# The new look (approved 23 Nov 2026)

Drawn on 14 Nov 2026 after Bharat said the whole app feels like a side project, and approved by him on
23 Nov for Build 16. Copied here on 23 Nov from the canvas "Arka UI polish: jobs and the product look"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a), unchanged since 14 Nov.

| Board | What it shows | Size |
| --- | --- | --- |
| JobPicture | The job's picture: today's stage icon, initials, and the 9-segment ring that replaces them | 1200 x 620 |
| Look | The rules: colour, type and pieces | 1200 x 780 |
| JobsToday | Jobs on the phone in Build 15, for comparison (its picture is stored on the canvas) | 390 x 844 |
| Main | Jobs on the phone, proposed | 390 x 844 |
| JobPage | The job page on the phone, proposed | 390 x 1400 |
| Home | Home on the phone for a sales executive, proposed | 390 x 1000 |
| JobsWindows | Jobs on Windows, proposed | 1366 x 900 |

- The boards are HTML for the design canvas: they load the canvas's `support.js` and Inter from Google
  Fonts, so they render on the canvas, not from this folder. `canvas.json` is the canvas layout as of
  24 Nov, 4:26 pm (both pages: "The look and jobs" and "Leads and the rest").
- At the start of Build 16, render each board to PNG (phone boards 390 px wide, Windows 1366 px) next to its
  HTML, so `tool/compare.py` can compare screenshots with them.
- From Build 16 on these win over `design/css/arka-ui.css` and the 1 Nov boards on colour, type, cards and
  icons. The 1 Nov boards still give the layout and content of the screens not redrawn here.
- The rules in short are in `docs/HANDOVER.md`, section 5. Names and numbers in the boards are samples.

## Leads and the rest of the app (approved and locked 24 Nov 2026)

On 24 Nov Bharat said these boards are good except how the stages are shown (request R25). The stage card
and the 6-segment ring on them are replaced by Progress and a ring of 4 parts
(`docs/leads-visits-quotes.md`, section 3), which he approved the same day (R26). They are redrawn at the
start of Step 1 together with the boards for the visit steps and the meeting. Everything else on these
boards is locked.

Request R24: polish the Leads section, then the screens outside Leads, UI only. Drawn in the approved look
and put on the same canvas, on the page "Leads and the rest"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-leads). The files are in `leads/`: each board as
canvas HTML and as a PNG (rendered at twice the size, so a 390 px board is 780 px wide).

| Board | What it shows | Size |
| --- | --- | --- |
| LeadsQueue | Leads on the phone: the "Up next" card, then two-line rows in groups | 390 x 1000 |
| LeadPage | The lead page on the phone: ring header, whose move, stage card, Activity as a timeline | 390 x 1790 |
| LeadDetails | The Details tab: contact, system, site, payment | 390 x 1570 |
| CallOutcome | The sheet after a call: result, what she said, next follow-up, one Save | 390 x 844 |
| AddLead | Add a lead: four fields and one button | 390 x 720 |
| LeadsWindows | Leads on Windows, list view: the count strip and one table | 1366 x 1010 |
| LeadsPipeline | Leads on Windows, pipeline view: one column per stage | 1366 x 1010 |
| LeadPageWindows | The lead page on Windows: activity on the left, the facts on the right | 1366 x 1030 |
| MyDay | My Day on the phone, in the same rows as Leads | 390 x 1100 |
| More | More on the phone: one plain menu, no coloured tiles | 390 x 1030 |

What is new in these boards, on top of the rules in `docs/HANDOVER.md`, section 5:

- The lead's picture is a ring of 6 segments (New, Contacted, Survey booked, Survey done, Quote sent, Won)
  around the customer's initials. Done segments are green and the current one takes its status colour. It
  means the same as the job ring: how far along. The lead score stays as 5 small dots beside the name.
- The queue opens with one "Up next" card (the most urgent lead and the only green button), then rows of
  two lines: the name and when it is due, then the action and its context.
- The queue views are one row of chips that scrolls sideways; the chosen chip is dark ink. No helper
  paragraphs and no chips wrapped over two rows.
- The lead page mirrors the job page: the first card says whose move it is, what and by when, and holds
  the one main button. Activity is a timeline on a rail with plain line icons in hairline circles.
- The sheet after a call: Result as tiles (3 by 2), "What she said" as tiles (2 by 2), an optional note,
  the proposed next follow-up and one Save. A chosen tile is green tint `#E7F3EA` with a green border.
- Tabular figures go only on numbers (times, dues, money, counts), never on a whole screen: with Inter a
  screen-wide `tabular-nums` widens the hyphen in words such as "Follow-up". In Flutter use
  `FontFeature.tabularFigures()` only in the numeric text styles.

The boards are made by the small generator in `leads/gen/` (Python, no packages needed to build):

```
ARKA_OUT=/tmp/arka-design python3 design/new-look/leads/gen/build.py          # writes root/project/*.dc.html and preview/*.html
ARKA_OUT=/tmp/arka-design python3 design/new-look/leads/gen/canvas_index.py   # writes root/project/canvas.json
ARKA_OUT=/tmp/arka-design python3 design/new-look/leads/gen/shot.py           # needs playwright and Chrome; writes shots/*.png and flags cut text
```

`lib.py` holds the colours, the icons and every shared piece (rows, cards, chips, the ring, the timeline),
so a change there reaches every board. Before sending `canvas.json` to the canvas, read the live one first:
people move boards by hand.

## The small drawings and marks (approved 24 Nov 2026)

Request R28, solution section 14. One style: ink lines 2.5 px with round ends, white shapes on a soft green
circle (`#E7F3EA`), one green accent (`#1F6B3A`). The files are in `art/`; `b_art.py` in `leads/gen/`
draws them (`python3 design/new-look/leads/gen/b_art.py design/new-look/art`).

| File | Where it is used | Line under it (sample) |
| --- | --- | --- |
| `all-done.svg` | My Day when everything is done | All done for today |
| `empty-list.svg` | A list with nothing in it: no calls due, no quote requests | No calls due right now |
| `won.svg` | The won moment | Booked: Ritu Agrawal |
| `verified.svg` | The meeting starts with the right code | Verified |
| `wait-at-door.svg` | The wait clock at the door | Waiting at the door |
| `mark-ok.svg`, `mark-note.svg`, `mark-no.svg` | Beside a result in words: the loan pre-check (fine, with a note, will not work), Verified and Not verified on a visit | |

- `Art.png` and `Art.dc.html` are the sheet that shows each one in its place; on the canvas it is "The
  small drawings and marks", on the page "Leads and the rest".
- One drawing on a screen at most, 120 px on the phone. Never on a list that has rows, a form or a sheet.
  A mark always comes with its words. No emojis on the app's own screens.
- In Flutter the SVG files need a package (`flutter_svg`) or are redrawn with the canvas; decide in
  Step 1 and write it in `app/lib/core/ui/UI.md`.

## Approved sketches to draw as boards (Step 1, Part A)

Drawn on 25 Nov as the Part A boards (section "Step 1, Part A" below). Bharat approved these on 24 Nov from rough
sketches in the chat. What each sketch showed stays here for reference. Draw each in the
new look with the pieces in `leads/gen/lib.py`, put it on the canvas, and get his yes before the code.
The rules are in `docs/leads-visits-quotes.md`; this is what each sketch showed.

| Board to draw | What the sketch showed |
| --- | --- |
| The Progress card and the 4-part ring (lead page, phone and Windows; solution section 3) | Header: the ring around the initials, 4 parts, lit for Contact and Quote, gray for Site visit and Booking; under the name "Hot" with a three-bar mark and "decides by 30 Nov, spoke yesterday". Card titled Progress with four lines, each an icon, the name, and its state: Contact, tick, "Connected 28 Oct, Anjali". Site visit, calendar icon, "Booked Sat 7 Nov, 11:00, Aryan", with an amber tag "Not done yet". Quote, tick, "Sent Q-0118, ₹2,05,000, 2 Nov", with a gray tag "Before the visit". Booking, dashed circle, "Open". It replaces the stage card on LeadPage and LeadPageWindows; rows and pipeline cards show the rating word in place of the dots |
| The visit bar (section 11, A) | A slim bar above the tab bar on every screen: an arrow icon, "On the way to Ritu Agrawal", under it "Since 10:20 · visit at 11:00", and one button on the right, "I have reached". The button changes with the step: Type the code, End the meeting |
| The visit row in My Day (section 11, B) | One row for the whole visit: "10:30", "Site visit, Rakesh Sharma", "Kamla Nagar · leave by 10:05"; a line of four steps (Confirmed with a tick, On the way as the current one, Reached and Meeting still gray); one button, "Start the trip". In Activity a visit is one line with the steps folded inside |
| Ask once (section 11, C) | On the sheet after a call, a block "Still to ask, for the rating" with three lines: "Own house?" with Yes and No; "Monthly bill?" with a number field; "Decides when?" with This month, 1 to 3 months, Later. Only the missing ones show |
| The first call form (section 12) | Title "First call · Ritu Agrawal", beside it what the lead came with ("From the Meta form: Sikandra, bill ₹4,000 to ₹5,000") and "saved as you type". Two columns on the tablet, one sheet on the phone. Left: Monthly bill (number, with "About 4 kW" beside it); Size wanted (3, 4, 5, 6, 8, 10 kW); System type (On-grid, Hybrid, Off-grid); Phase (Single phase, Three phase, with "three phase from 5 kW" and Three phase off below 5 kW); Own house, with the right to the roof (Yes, No); Decides when (This month, 1 to 3 months, Later). Right: How they will pay (Own funds, Bank loan, Not decided); for Bank loan the pre-check: Registry (Applicant's name, Family member, No registry), Electricity bill (Same name, Another name), Applicant's age (Under 55, 55 or more), Files ITR (Yes, No; shown only for No registry); the result as one coloured line ("Loan looks fine", "Loan possible, with a note: ...", "Loan will not work: ..."); Notes at the bottom. A chosen option is the green tint with a green border. Structure sits folded under "They mentioned" |
| The close sheet (section 13) | Not sketched. Groups as chips or a short list (Price, Competitor, Timing, Interest, Finance, Eligibility, Site, Contact, Our side, Other), then the reasons of the chosen group, then only the facts that reason asks, and one line saying how the lead will close (Lost, Nurture until a date, Disqualified) |
| The visit steps and the meeting (sections 4 to 6 and 15) | Not sketched. The lead page's first card changes with the step: Call to confirm, Start the trip, I have reached, Type the code (four boxes, No code under them), the meeting with its clock, End the meeting with its results. In the meeting the requirement and the photos are a must: show the two as lines with their state ("Requirement: saved", "Photos 2 of 4"), End the meeting closed until both are in, and under the photos the one way out, "The customer did not allow photos", with its reasons. Also the wait clock, Another time, and Running late |

## The app icon and the 3D pictures (25 Nov 2026, request R32)

Bharat asked for the artwork in the glossy 3D finish of the ST Green logo (the sheet "11A Solar roof, clean
letters" on the canvas "ST Green Logo Concepts"), and made that roof the official app icon. The files are
in `art3d/`; `leads/gen/b_art3d.py` draws them (`python3 design/new-look/leads/gen/b_art3d.py
design/new-look/art3d`).

**Status:** the app icon is decided. The set of 25 pictures is proposed and waits for his yes; until then
the line drawings in `art/` stand.

| Files | What |
| --- | --- |
| `app-icon.svg`, `app-icon/app-icon-1024.png` and 512, 192, 96, 48 | The app icon: the ST Green roof with its panel and the sun on a white plate. Redrawn as a vector from the logo sheet, so it is sharp at every size |
| `app-icon-foreground.svg` | The same mark with no plate, sized for Android's adaptive icon (inside the safe circle); the background layer is plain white |
| `notification.svg` | The one-colour mark for the Android status bar |
| `roof`, `sun`, `house` | The brand's own pictures: login, the Home greeting, All done |
| `flame`, `sun`, `snow` | The rating: Hot, Warm, Cold |
| `phone`, `chat`, `calendar`, `navigate`, `pin`, `door`, `code`, `shield`, `camera`, `clipboard` | The call, the message, the visit and the meeting |
| `quote`, `coin`, `bank`, `helmet`, `trophy`, `clock`, `bell` | The quote, the booking amount, the loan, the technical survey, Won, waiting, notifications |
| `done`, `note`, `no` | A result in words: fine, with a note, will not work |
| `png/` | Every picture as a PNG at 288 px (3 times the 96 px grid) |
| `AppIcon.png`, `Art3D.png` and their `.dc.html` | The two sheets as on the canvas |

- **The finish:** soft shapes on a 96 px grid, each filled with a gradient from light at the top left to
  dark at the bottom right; one white gloss mark; a soft shadow on the ground; no outlines. The colours are
  the logo's: forest `#2E7D32`, deep green `#1B5E20`, gold `#F9B233`, panel blue `#205495`, with silver
  and ink for neutral parts.
- **Where they go, if approved:** the moments and empty lists; the Home greeting; the rating word on a
  lead; a result said in words. Never in the tab bar, on buttons or in front of every list row: those keep
  the line icons. One large picture on a screen at most (120 px on the phone); the small ones are 20 px
  beside a word.
- **In Flutter:** use the PNG copies (or export 1x, 2x, 3x). The SVG files use blur filters for the
  shadow and the glow, which `flutter_svg` does not draw.
- **The app icon in the build:** Android takes the foreground and a white background (adaptive icon) and
  the notification mark; Windows takes an `.ico` made from the 256, 48, 32, 24 and 16 px sizes. Set this up
  in Step 1 with the new look.

## Screens with the pictures, Progress and the rating (25 Nov 2026, request R33, proposed)

Bharat asked to see screens with the 3D pictures in use, and whether the set covers the app. Five phone
screens are drawn in `leads/` (HTML and PNG; `Screens3D.png` shows them side by side) and on the canvas in
the row "Screens with the pictures, Progress and the rating". `leads/gen/b_screens3d.py` draws them.

| Board | What it shows |
| --- | --- |
| HomeMorning | Home: the sun with the greeting, the day's counts, the next visit as one card with its steps |
| LeadsRated | Leads: the 4-part ring and the rating (flame, sun, snow ball with the word) on every row |
| LeadProgress | The lead page with the Progress card, the 4-part ring, the rating and "Why Hot" (the first real board of the locked Progress, solution section 3) |
| MeetingVerified | The meeting after the code: Verified, the clock, and the two musts of section 15 (requirement, photos) |
| WonMoment | Won: the trophy, the booking amount and the job |

**What the 3D set covers, and what it does not**

- The app uses 82 different line icons today (tab bar, buttons, rows, menus). They stay as they are; the
  3D set does not replace them.
- Covered by the 25 pictures: every place where a picture is planned in the leads, the visit, quotes and
  the technical survey (moments, empty lists, the rating, results).
- Not drawn yet: no search results, no network, something went wrong, Lost, an update is ready, attendance
  check-in; inventory (not specified yet); Jobs (on hold).

## Every icon from the new set (25 Nov 2026, request R34, approved)

Bharat approved the 3D pictures ("now the app looks lively") and asked for every icon and drawing in the
app to use them. This replaces the look's old rule "icons in one line weight".

- **The set is 51 pictures** in `art3d/` (SVG, and PNG at 288 px in `art3d/png/`). The sheet is
  `art3d/Art3D.png`. The line drawings in `art/` are replaced and kept only as history.
- **Every board in `leads/` is redrawn with them**: the tab bar, the quick actions, the More menu, My Day,
  the timeline, the Windows sidebar. The sidebar's mark is the app icon.
- **Three things stay plain lines:** arrows (back, next, open), a tick inside a line of text, and the
  glyph on a filled green button.
- **The tab bar:** the open tab's picture is in full colour with a green label; the others are the same
  pictures in gray at 72%.
- **Sizes:** a picture is drawn about a third larger than the line icon it replaces (a 20 px line icon
  becomes a 27 px picture), because each picture carries its own shadow.
- **The mapping** from the old line names to the pictures is `THEME3D` in `leads/gen/lib.py` (34 names).
  The app itself uses 82 line icons: in Step 1 each gets its picture from the set, and one that has none
  is drawn first in `leads/gen/b_art3d.py` in the same finish.
- **Redrawn in Part A (25 Nov):** the boards of 24 Nov (LeadsQueue, LeadPage, LeadsWindows, LeadsPipeline,
  LeadPageWindows) now show the 4-part ring, the rating and the Progress card, like LeadsRated and LeadProgress.
- **One exception, WhatsApp (25 Nov, request R35):** Bharat found that the set's `chat` picture, a green
  bubble with three dots, reads as a text message, and wants the real WhatsApp icon. WhatsApp buttons and
  WhatsApp lines carry WhatsApp's own icon: the official file from Meta's brand page
  (https://about.meta.com/brand/resources/whatsapp/whatsapp-brand), unchanged. Do not redraw it, do not
  give it the 3D finish, do not recolour it, and do not draw a look-alike: Meta allows only its own files.
  The file comes from Bharat and goes into `art3d/brand/`. Until it is there the boards keep the green
  bubble as a stand-in. The `chat` picture stays for notes and messages that are not WhatsApp.
- **Not redrawn:** the Jobs boards on the canvas page "The look and jobs" keep their line icons, because
  Jobs are on hold.

## Sketches shown 25 Nov (request R35), approved the same day (R36)

Shown in the chat as one sketch with four small phone cards. They become boards in Step 1, Part A: the
update popup and the Location pieces (solution, sections 16 and 17).

- **The Location line, empty.** In Details, the Address card: the address row with Directions, the
  landmark row, then a new row "Location: no location yet" with two buttons, Paste location (main) and
  Ask on WhatsApp.
- **The check card** (a sheet after a paste): "Location found", "Near Sikandra, 6.2 km from the office",
  the pasted link in small quiet text, See on the map, and the buttons Save location and Cancel. Far away
  it shows a gold note: "This is 212 km from the office. Check what was sent".
- **The Location line, filled.** "Near Sikandra, 6.2 km from the office", under it "From the customer, by
  Anjali, 25 Nov", a small "Confirmed at the site" mark once a visit proved it, and the buttons Open in
  Maps (main), Copy and Change.
- **The update popup.** A centred card: the update picture from the 3D set, "A new version of Arka is
  ready", "Build 17, you have Build 16", up to three lines of what is new, and the buttons Update now
  (main) and Later. At most 3 times a day (solution, section 17).

## Step 1, Part A: the boards (25 Nov 2026, request R37, waiting for his yes)

Bharat said "let's go, build Step 1". Part A draws everything that changes, for his yes before any code. On the
canvas the new boards are on the page "Step 1: new screens" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-step1); the redrawn ones stay on "Leads and the
rest". Files: `leads/` (HTML and a PNG at twice the size). Generator: `leads/gen/b_step1.py` (new boards) and
`leads/gen/b_parts.py` (the shared pieces: the Progress card, the visit steps, the visit bar, the visit row, the
Location line, the one-tap choices, the sheet).

**New boards**

| Board | What it shows | Solution |
| --- | --- | --- |
| VisitFlow | The lead page's first card through the visit: to confirm (60 minutes before), the one tap after the call, on the way, reached with the code sent, typing the code, in the meeting with the two musts | 4, 5, 15 |
| VisitWhenNot | Nine ways out: no answer, another time (who moved it), the customer is not here (the wait clock), running late (the WhatsApp text), cannot go (give to another executive), no code (reason and photo, Not verified), no photos (the one way out), the pin is far from here (move it), still in the meeting | 4, 5, 15, 16 |
| VisitBar | The visit bar above the tab bar on any screen: the customer, the step and the next button | 11 A |
| VisitCode | The customer's code: four boxes, the time left, Send again, the distance to the pin, No code | 5 |
| MeetingEnd | End the meeting: the two musts done, how ready the customer is with the day, what comes next (the quote three ways, a technical survey, booked, close) | 6, 15 |
| AskOnce | The sheet after a call with "Still to ask, for the rating": own house, the bill, decides when; only what is missing | 11 C |
| CloseLead | Closing with a reason: the groups, the reasons of the group, the facts that reason asks, and how it closes (Lost) | 13 |
| LocationPaste | Details with an empty Location line (Paste location, Ask on WhatsApp, how to copy one) and the check sheet after a paste | 16 |
| UpdatePopup | The update popup on opening: the build, what is new, Update now, Later, which of the 3 times today | 17 |
| FirstCallPhone | The first call form on the phone: Need, Home, Money with the loan pre-check, Decision, Notes, what the call does to the rating, how the call ends | 12 |
| FirstCallTablet | The same form on the tablet: what we know on the left, the blocks in two columns, the endings in a bar | 12 |

**Redrawn to the locked solution:** LeadsQueue, LeadPage, LeadDetails, CallOutcome, AddLead, LeadsWindows,
LeadsPipeline, LeadPageWindows and MyDay. The 6-part ring, the score dots and the stage card are gone: the
4-part ring, the rating word with its picture (none for a lead with no talk yet), the Progress card, "Why Hot" on
Windows, visit words in place of survey (Visit booked, Visit done), "visit not done" when the quote went first,
a visit as one folded line in Activity, the Location line in Details and Add a lead, and one row per visit in
My Day.

**Choices made while drawing** (inside the locked solution; say if any should change):

- The visit bar shows the customer's name with the step under it ("On the way since 10:07"), so it fits a
  phone; the sketch had "On the way to Ritu Agrawal" in one line.
- On Windows the rating is its own column in the Leads list and a Rating filter, so it can be sorted. A Hot
  view sits beside the other views on the phone and on Windows.
- The Location line, when set, has Open in Maps as its button, with Copy and Change as links. With no pin,
  Open in Maps on the visit searches the typed address, as Directions does today.
- The first call form on the tablet is a full page without the sidebar, with what we know on the left.
- On the phone the registry choices stack in three lines, so their full words fit.
- Make it now in End the meeting shows greyed, "with the price list, in Step 2".

## The quote PDF (26 Nov 2026, request R44, shown, waiting for his word)

Bharat, 26 Nov, 11:27 am: "first let's design the pdf how it will look design me the quote pdf smartly and good
looking". This is the look of the quote PDF that Arka makes and sends (solution section 18, Part 3). A design
only: no app code.

- On the canvas: the page "Quote PDF" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quote), five A4 boards in
  reading order with nothing else on the page, so the page exports as one PDF. Added by a change to the live
  index: page id `quote`, boards at x = 0, 874, 1748, 2622, 3496 and y = 0, a title and one note.
- Files: `quote/` has each page as a board (`QuotePdf1` to `QuotePdf5`), a PNG at twice the size, and
  `ST-Green-quote-sample.pdf`: 5 pages, A4, about 450 KB, with Call and WhatsApp as live links.
- Generator: `quote/gen/`. `qdata.py` is the sample quote and every sum (run it: it checks itself);
  `qpages.py` draws the pages; `qbuild.py preview` renders them and warns of a page that is too full,
  `qbuild.py pdf` makes the PDF, `qbuild.py boards` writes the canvas boards. It needs Chrome, Playwright and
  the Poppins files (`npm install @fontsource/poppins`, folder in `QUOTE_FONTS`). On the canvas the boards load
  Poppins from Google Fonts, and the logo and the WhatsApp icon from two uploads (`QUOTE_LOGO`, `QUOTE_WA`).

**The look.** ST Green's brand, as on its posts, not the app's look: the logo file `design/stg-logo-600.png`,
Poppins, deep green #1B5E20, forest #2E7D32, gold #F9B233, cream #FFFBED, with the app's 3D pictures. The
pages are white, so a customer can print one for a bank file; only page 1 has a green band. A4, drawn for a
phone first: on each page the headline and the big figures read without zooming, and the detail is there for
those who zoom or print. Nothing a customer reads is smaller than 12 px.

| Page | Its job | On it |
| --- | --- | --- |
| 1 The offer | Answer what, how much and what it saves, on one screen | The customer, the size, three chips (PM Surya Ghar, the DISCOM, the connection); the price sum (You pay ST Green, less Subsidy to your bank, is Your net cost) with one line on when the subsidy comes; three estimates (saves a month, pays for itself, units a year); the kit in four cells; the sales executive with Call and WhatsApp |
| 2 The system | Say what is fitted | How on-grid works in four pictures, with the line that it has no battery and rests in a power cut; a card each for the panels, the inverter, the structure and the wiring, with the warranty as a pill; the paperwork we do; what is not in the price |
| 3 The savings | Make the money case, marked "Estimates, not guarantees" | The bill today and with solar as two bars; units month by month, with the customer's own use as a dashed line and the extra over it in a darker gold; the payback on a 25 year bar; how it was worked out |
| 4 Price and payment | The exact money | The price table down to the net cost, with the last day of the quote; the three payments with their amounts; how the subsidy reaches the customer in three steps, and that it is not taken off what he pays us; Ready to book, with Call and WhatsApp |
| 5 Next steps and terms | What happens after his yes, and the formal end | Six steps with who does each (You, ST Green, the DISCOM, the government); the four papers to keep ready; why ST Green; the terms; two signature boxes for the bank file |

Changed since: the words for the parts on pages 1 and 2, and page 3, which has no units graph now. See the
third round (request R46) at the end of this file.

**What makes it smart.**

- One set of inputs feeds every figure, so the pages cannot disagree: the price sum, the payments, the units,
  the bill and the payback all come from `qdata.py`.
- It is the customer's own: the name, the area, the DISCOM, the connection, the bill.
- The subsidy is shown as it is: paid by the government into the customer's bank account after the net
  meter, never as a discount from ST Green.
- The buttons work inside the PDF: Call dials, WhatsApp opens the chat with "I want to talk about quote
  Q-0118".
- Each page has one job, so pages can be switched on or off as in Quote Maker.
- The template holds: a long name steps down in size, a zero discount drops its row, the chart sets its own
  scale. Tried with a second customer (5.4 kW, a name of 27 letters).

**Sample or real.** Real: the logo, the tagline, the address, the two phone numbers, "100+ families", the
subsidy amounts (₹78,000 central and ₹30,000 UP at 3 kW and above), the four papers (the app's own WhatsApp
text), the payment split 35 / 50 / 15, and the makers' warranties (Waaree 12 years product and 30 years power,
Growatt 5 years; checked on 26 Nov). Sample: the customer (from the demo story), the price, the tariff slabs
and the month by month sun pattern (stand-ins until Quote Maker's own settings come), the words of the terms
and of "Not in this price", the wiring list, and the two pills marked "from Settings". The GSTIN is a slot.
The call number is the booking number until the executive's own comes from Settings. Every page carries a
SAMPLE mark, which the real PDF does not have.

**Not drawn yet** (after his word on this look): the loan payment block (the token, the bank loan, the
balance); two options side by side (Q-0118 and Q-0118 B); hybrid and off-grid (the battery and what runs in a
power cut); commercial; a light version for printing; the customer's own roof photo from the visit on
page 2. Open for Bharat: is this the main design in place of Quote Maker's two (ST Green Signature and
ST Green Classic), or a third beside them.

## The quote PDF, second round: new part pictures, a table, the short quote, and the name Sunlit (26 Nov 2026, request R45, shown, waiting for his word)

Bharat, 26 Nov, 12:06 pm, on the first PDF: the pictures for the panels, the inverter, the structure and the
wiring were not drawn for them (the app icon's roof, a bolt, a helmet and a shield stood in). He likes page 2
as four cards and wants a table version too. He wants a short version of the whole PDF, in 2 pages or 3, that
also says what sets ST Green apart in Agra and Mathura. And he wants a name for the look. Design only, no app
code.

**Six new pictures** in the finish of the 3D set: `panel`, `structure`, `cable`, `inverter`, `dbbox` (the
protection box) and `earth` (earthing with the lightning rod). Drawn in `quote/gen/qart.py`; SVG files in
`quote/parts/`; the sheet is `quote/New-part-pictures.png`. They wait for his yes. Once approved they move into
`leads/gen/b_art3d.py` and `art3d/` like every picture of the set, and the app's quote screens use them.

**Page 2, two ways.** `QuotePdf2`: the four cards he likes, now with the new pictures and the ZAM structure.
`QuotePdf2Table`: one table with a row for each of the six parts in the order the power travels (panels,
structure, cables, inverter, protection, earthing): what is fitted, why it matters, the warranty. One of the
two goes into a PDF; which one can be a page choice in Settings.

**The short quote, 3 pages** (`QuoteShort1` to `QuoteShort3`, `ST-Green-quote-short-sample.pdf`, about 390 KB).
He asked for 2 pages and allowed 3; 3 keeps every page easy.

| Page | Its job | On it |
| --- | --- | --- |
| 1 The offer | What, how much, what it saves | Page 1 of the full PDF, with the kit as five picture tiles |
| 2 Every part | Why ST Green | "Every part matters, not only the panels": the six parts down one line, each with what we fit and why it matters; "Chosen part by part by Shravan, our engineer"; "Comparing quotes? Ask each vendor what they fit for these six parts" |
| 3 The steps and the money | What happens next | Six steps with who does each and what is paid at each (35% at booking, 50% before dispatch, 15% after fitting, the subsidy into the bank); the four papers; Call and WhatsApp; four terms |

**How his point about other vendors is said.** No vendor is named and nothing bad is said about anyone. The
page says that quotes get compared on the panel and the price, shows what ST Green fits in the parts nobody
compares, and tells the customer to ask every vendor the same six things.

**Checked on the web, 26 Nov:** ZAM is a coat of zinc, aluminium and magnesium that resists rust several times
better than plain galvanised steel (its makers say 3 to 20 times); solar DC cable is made for sunlight, heat
and moisture, and ordinary house wire fails on a roof. To confirm with Bharat: ZAM as the usual structure, the
words for the cable, the earthing and the protection boxes, and the line about Shravan.

**Sunlit: the name of the look.** Bharat asked for a name for the style of the app and the PDF (the icons, the
look, the feel), so he can ask for designs by it later. The name given is **Sunlit**; Arka Gloss and Dhoop were
offered beside it. The board `Sunlit` is its card. Its five rules:

1. Lit from the top left: every picture is a soft 3D shape, light at the top left, darker at the bottom right,
   one gloss mark, a soft shadow on the ground, no outlines (the 3D set in `art3d/`).
2. The logo's colours: forest #2E7D32, deep green #1B5E20, gold #F9B233, cream #FFFBED, panel blue #205495.
   Green for us and for done, gold for the sun and for the one figure that matters. On a quote the green of what
   is ours (captions, a table's head, the green button, the step circles) is forest #2E7D32, as on the Sunlit
   card, flat, with no gradient; deep green stands beside it for dark words on a mint ground (1 Dec 2026, request
   R81). The app's own `tint` token is #1F6B3A, a darker green from the look of 23 Nov: it is not the card's
   forest, and whether the app moves to forest is his to decide (`docs/testing-notes.md`, note 123).
3. Calm white cards: white, a hairline edge, round corners, plenty of air; one green button on a screen or a
   page.
4. Big figures, plain words: Poppins on what a customer sees (quotes, posts), Inter inside the app.
5. One job at a time: each page or screen answers one question; an estimate is always marked as one.

On the canvas: the page "Quote PDF, short" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and the page "Quote PDF: options and the
style" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemore). The page "Quote PDF" keeps the five full pages, now with the new pictures.
`gen/qbuild.py pdf` makes both PDFs; `gen/qbuild.py preview <names>` renders only the named pages.

## The quote PDF, third round: what ST Green fits, on-grid and hybrid (26 Nov 2026, request R46, shown, waiting for his word)

Bharat, 26 Nov, 12:40 pm, on the second round: keep "You book. We do the rest." in the short quote as it is in
the full one; take "What you get" off its page 1, and the line under "Every part matters, not only the panels";
for each part say why this make or material is the better one, not what the part does, short and crisp; make
the short quote for on-grid and for hybrid; in the full quote change the part words the same way and take out
the units graph. He also set what ST Green fits. Design only, no app code.

**What ST Green fits** (his rules; in `quote/gen/qdata.py` and in the solution, section 18, Part 3).

| Part | His rule | Said on the PDF as |
| --- | --- | --- |
| Inverter | Deye by default, on-grid and hybrid | "Our first choice in inverters", the 5 year warranty, units live on the phone. In a hybrid: one box runs the panels, the battery and the grid |
| Structure | The customer's choice: ZAM (width 160 mm), HDG (width 150 mm), Pre-GI (normally less) | ZAM: a zinc, aluminium and magnesium coat that seals cut edges and resists rust several times longer than galvanised steel. HDG: dipped whole in molten zinc after cutting and welding, so every edge and joint is coated. Then the width and the legs |
| Cables, AC and DC | Havells or Polycab only; pure copper, not copper coated; 4 sq mm on single phase up to 5 kW, 6 sq mm on three phase from 5 kW, 10 sq mm from 10 kW | "Pure copper, not copper-coated wire: less loss and less heat. Havells or Polycab only" |
| Battery | A hybrid may have one | "Lithium, not tubular: many more charge cycles, no water to top up, and a fraction of the space" |

The other parts keep their make and get a reason in the same way: the panels (India's largest panel maker;
TOPCon cells give more power in heat and weak light; DCR, so the subsidy applies), the protection (two boxes,
not one), the earthing (three separate pits, not one shared).

**The pages.**

| Board | What changed |
| --- | --- |
| `QuoteShort1`, `QuoteShortHybrid1` | Page 1 of the short quote without "What you get": the band, the price sum, three bigger estimate tiles, the executive. A long amount steps down in size to stay inside its cell |
| `QuoteShort2`, `QuoteShortHybrid2` | No line under the heading. The columns are "What we fit" and "Why this one". Six parts on-grid, seven with the battery. Changed again the same day: a plain table with no description (request R47, the next section) |
| `QuoteShort3`, `QuoteShortHybrid3` | The six steps as cards with a picture each, as on page 5 of the full quote; under them the three payments; then the four papers, Ready to book and four terms |
| `QuotePdf1` | The kit strip: Deye, and the structure with its width and legs |
| `QuotePdf2`, `QuotePdf2Table` | The same reasons as the short quote; the table's middle column is "Why this one" |
| `QuotePdf3` | No units graph. In its place three figures: your roof makes, your home uses, so your bill falls by |
| `QuotePdf4` | In the three payments the percent sits beside the amount |
| `Sunlit` | Seven part pictures: the battery is new (`battery` in `gen/qart.py`, `parts/battery.svg`, on the sheet `New-part-pictures.png`) |

PDFs: `ST-Green-quote-sample.pdf` (5 pages), `ST-Green-quote-short-ongrid-sample.pdf` and
`ST-Green-quote-short-hybrid-sample.pdf` (3 pages each). `ST-Green-quote-short-sample.pdf` is gone.

**The two samples** (`qdata.use('ongrid')` or `qdata.use('hybrid')` picks the one the pages draw). On-grid:
Ramesh Chandra Saxena, 3.24 kW, Deye 3 kW, ZAM, quote Q-0118. Hybrid: Manoj Tiwari, 5.4 kW, a Deye 5 kW hybrid
inverter and a Luminous 5 kWh lithium battery (the item in the app's product list), HDG, quote Q-0124, at a
sample price of ₹4,50,000. The subsidy in the hybrid is the same ₹1,08,000: it goes by the panels.

**Choices made while drawing, for Bharat to confirm.** The three payments sit under the six steps on page 3 of
the short quote. The on-grid sample shows ZAM and the hybrid one HDG, so both wordings can be seen. "Legs 6 ft
and 8 ft" is the app's "Height, front and back legs".

**Checked on the web, 26 Nov:** Deye gives a 5 year standard warranty on its on-grid and hybrid inverters and
shows the units in a phone app; MNRE has said that a rooftop system with a battery and a hybrid inverter gets
the subsidy, counted on the panels alone; Waaree is India's largest maker of solar panels.

**Open for Bharat:** what the widths 160 mm and 150 mm are measured on, and the figure for Pre-GI (its words
are left plain until then); his own reason for Deye, in a line; the battery makes and sizes offered with a
hybrid.

On the canvas: "Quote PDF" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quote), "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort),
"Quote PDF, short: hybrid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid) and "Quote PDF: options and the style"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemore). `gen/qbuild.py pdf` makes the three PDFs; `gen/qbuild.py sheet` draws
`New-part-pictures.png`; `python3 gen/qart.py parts` writes the SVG files.

## The quote PDF, fourth round: the short quote's parts as a plain table (26 Nov 2026, request R47, shown, waiting for his word)

Bharat, 26 Nov, 1:15 pm, on the third round: remove the description from the short quote and keep its parts in
table format; the warranty and the like are filled in the quote form and the PDF goes by that; an easy table,
simple yet smart; everything else seems fine. Design only, no app code.

- **`QuoteShort2` and `QuoteShortHybrid2`:** one table in a card. Columns: a picture, The part (in green), What we
  fit (the make and size in bold, its specification under it), Warranty (a pill). Six rows on-grid, seven with
  the battery, in the order the power travels. No description of a part. The heading, the line about Shravan and
  "Comparing quotes?" stay as they were.
- **The warranty comes from the quote form:** the PDF prints what the form holds for each part. In the samples
  only the makers' own warranties are filled (Waaree 12 yr product and 30 yr power, Deye 5 yr); the others show
  the stand-in "from the quote form" in a dashed pill (`WARRANTY_OPEN` in `gen/qdata.py`). The same stand-in
  replaces "from Settings" on `QuotePdf2` and `QuotePdf2Table`. In the real PDF a part with no warranty filled
  shows no pill.
- **The full quote keeps its reasons** ("Why this one") on page 2, as the four cards or as the table.
- **A lesson for anything drawn into a PDF.** A see-through stroke (`stroke-opacity`) made the gradient fills
  drawn after it come out faint in PDF viewers of the Poppler family, while Chrome's engine drew them right: the
  battery's green bars nearly vanished. The part pictures in `gen/qart.py` now use solid strokes, and see-through
  fills only (the structure, the cable and the battery changed; they look the same). Checked by drawing every page
  of the three PDFs in both engines (pypdfium2 and pdftoppm) and comparing them: no difference is left. The
  approved 3D set has one such stroke, the rim of its round marks (`disc` in `leads/gen/b_art3d.py`); it shows no
  difference on these pages and is left as it is. Run the same check when the app draws its own PDFs.

On the canvas: "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and "Quote PDF, short: hybrid"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid). Still open for Bharat from the third round: what the widths 160 mm and 150 mm
are measured on and the figure for Pre-GI; his own reason for Deye, in a line, for the full quote; the battery
makes and sizes offered with a hybrid.

## The quote PDF, fifth round: the last design changes (26 Nov 2026, request R48, shown, waiting for his word)

Bharat, 26 Nov, 1:31 pm, "one last change in the design": a proper sales executive icon; the warranty out of the
table and shown in a smarter way (mainly the panels, the inverter and the structure matter); ACDB and DCDB in the
table, Havells or Waaree only; earthing as 3 pits, 2 m, copper bonded, with the kind and the length changeable;
his name off the line "Chosen part by part by Shravan", with something smart in its place; and the headlines and
every such value changeable from the quote settings. Design only, no app code.

- **The sales executive** has a picture of his own, `executive` in `gen/qart.py` (`parts/executive.svg`): a
  person in the company's green jacket, a white shirt, a gold tie and a name badge. It stands in the executive's
  card on page 1 of both quotes, in place of the plain person. It waits for his yes with the seven part pictures;
  the sheet `New-part-pictures.png` shows all eight.
- **The short quote's table** (`QuoteShort2`, `QuoteShortHybrid2`): a picture, The part, What we fit (the make or
  the material), Size and details. No warranty column and no description. Rows: solar panels, structure, cables,
  inverter, battery (hybrid), ACDB and DCDB (Havells or Waaree), earthing (copper bonded; 3 pits, 2 m rods, with
  a lightning arrester). Since the sixth round (request R49) the table has two columns and each part is a bold
  line with its detail under it.
- **The warranty band** under the table (`warranty_card` in `gen/qpages.py`, the list in `qdata.warranties`):
  pale gold, the shield, and one cell for each part whose warranty a customer asks about: the panels (30 years on
  power, 12 on the product), the inverter (5 years), the structure, and the battery in a hybrid. Years not set
  yet show as an empty dashed box; the real PDF leaves such a part out.
- **The line without a name:** "A system is only as strong as its weakest part" and under it "So an engineer
  picks each of ours, for 25 years on your roof." No PDF names Shravan any more.
- **The full quote** takes the same facts on page 2: the cards say "ACDB and DCDB: Havells or Waaree" and "3
  earthing pits, 2 m copper bonded", and carry a warranty pill only for the panels, the inverter and the
  structure; `QuotePdf2Table` shows a warranty only in those rows. The stand-in now reads "from quote settings".
- **Everything is a setting.** The headlines and fixed lines are in `WORDS` in `gen/qdata.py`; the structure
  kinds and widths, the cable rule, the box makes, the earthing kinds and lengths and the warranty years sit
  beside it. The pages only print them. The app does the same from Settings, Quote Maker, with the quote form
  able to change a value for one quote (solution, section 18, "What can be changed, and where").

Open for Bharat: the warranty years of the structure (and of a battery); "GI boghi" earthing is read as a GI pipe
rod; and from before, what the widths 160 mm and 150 mm are measured on, the figure for Pre-GI, his reason for
Deye for the full quote, and the battery makes and sizes. Answered since (request R52): Boghi is the process of
doing the earthing, not a make, and the rod in it is GI or copper bonded.

On the canvas: "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort), "Quote PDF, short: hybrid"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid) and "Quote PDF" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quote).

## The quote PDF, sixth round: the table written his way, and a calmer last page (26 Nov 2026, request R49, shown, waiting for his word)

Bharat, 26 Nov, 1:57 pm, with a screenshot of one row ("6 × Waaree 540 W" in bold, "TOPCon cells, DCR" under
it): he liked it written this way. On the last page of the short PDF he wants the cards of "You book. We do the
rest." and, after them, "How you pay us" too, but the page feels cluttered: any solution? Design only, no app
code. The full quote is unchanged.

- **The short quote's table** (`QuoteShort2`, `QuoteShortHybrid2`): two columns after the picture, The part and
  What we fit. Every part is a bold line with its detail under it (`fit` and `fit_detail` in `qdata.parts`; they
  are the full table's `what` and `detail` unless a row says otherwise):

  | The part | The bold line | Under it |
  | --- | --- | --- |
  | Solar panels | 6 × Waaree 540 W | TOPCon cells, DCR |
  | Structure | ZAM coated steel | Width 160 mm, legs 6 ft and 8 ft |
  | Cables | 4 sq mm pure copper | AC and DC, Havells or Polycab |
  | Inverter | Deye 3 kW | On-grid, single phase |
  | Battery (hybrid) | Luminous 5 kWh | Lithium (LFP) |
  | ACDB and DCDB | Havells or Waaree | Breakers and surge guards |
  | Earthing | 3 copper bonded pits | 2 m rods, with a lightning arrester |

  The warranty band, the line about the weakest part and "Comparing quotes?" stay under it.
- **The last page** (`QuoteShort3`, `QuoteShortHybrid3`): the clutter came from six blocks in six looks. Now
  there are four, with 46 px of air between them:
  1. The six step cards, as he likes them: a little taller, with bigger pictures (`steps_grid(True)`). The
     words keep their size, so every line breaks where it did.
  2. "How you pay us" as one soft green band of three cells (`pay_band`): "35% at booking", "50% before
     dispatch", "15% after installation", each over its amount in big figures; the total stands at the right of
     the heading ("₹1,85,000 in three payments"). No numbered discs and no notes, so the payments are not mixed
     up with the six steps. The cells stand under the three columns of cards.
  3. One closing bar: "Ready to book?", Call and WhatsApp, and inside it a darker strip that reads "Keep ready"
     and then "Aadhaar · PAN · latest electricity bill · bank passbook or cancelled cheque". The card "Keep
     these four ready" is gone from this page.
  4. The terms as one paragraph of small print (12.5 px), which also says how to pay and that every payment
     gets a receipt.

  The words in the cards, the band and the bar all start on one line down the page (63 px from the edge).
- **Dropped from the short quote, to be put back if he asks:** the note under each payment ("Your token counts
  in this", "Then we send the material", "When the system is fitted"). Step 1 already says the token counts in
  the first payment. The full quote keeps the three payment tiles with their notes on its page 4, and the
  papers card on its page 5.
- **The new fixed lines are settings** like the other headlines: `pay_label`, `pay_total`, `book_title`,
  `book_sub`, `papers_label`, `papers_line` and `terms_label` in `WORDS` (`gen/qdata.py`).
- **Checked:** every page has room above its footer and no word is cut; the four changed pages draw the same
  in Chrome's engine and in Poppler. At 96 px an inch the only pixels over the limit are one or two on the
  right edge of page 1, where the full-width green band ends; they were there before and are the two engines
  rounding that edge differently. Drawn larger, a few pixels inside big bold figures differ too: that is the
  two engines smoothing letters, not a fault.

On the canvas: "Quote PDF, short: on-grid" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshort) and "Quote PDF, short: hybrid"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quoteshorthybrid). The open questions of the fifth round still stand.

## The quote maker, a first draft: the flow, the screens and the quote number (26 Nov 2026, request R52, shown, waiting for his word)

He asked for a smarter way to make a quote and to set it up, as flexible as Quote Maker, on the phone and on the
PC, with a good number for a customer who has several requirements. The rules are in
`docs/leads-visits-quotes.md`, section 20. Nine boards, drawn by `leads/gen/b_quotemaker.py`, saved in
`design/new-look/quotemaker/`, on the canvas page "Quote maker: draft" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemaker).

| Board | What it shows |
| --- | --- |
| `QuoteFlow` | The five steps, and what makes it flexible: every part three ways, what Arka works out, any hand |
| `QuoteNumber` | The number piece by piece, one customer's four asks, where the number shows (the app, the PDF, the file) |
| `QuoteFile`, phone | The customer's quote file: option A sent as Rev 2, option B a draft, Add an option |
| `QuoteBuild`, phone | Making the quote on one screen: the customer from the lead, size and type, a kit, the system as the PDF's own table, price and terms, the check |
| `QuotePick`, phone | The picker for a part: what fits, a search, the makes, the models, Not in our list, Office decides |
| `QuoteSend`, phone | The PDF, Short or Full, the message, and Send on WhatsApp |
| `QuoteAddProduct`, phone | A part typed in a quote added to the product list |
| `QuoteBuildWindows`, PC | The options as tabs, the builder with the panels' dropdown open on a typed search, the PDF live |
| `QuoteProductsWindows`, PC | Settings, Quote Maker, Products: categories, makes with their models, Paste a list, Typed in quotes, Last changes |

- **One sample all the way.** Manoj Tiwari, the customer of the hybrid PDF sample, with Gaurav: option A, 5 kW
  on-grid, sent and then revised; option B, 5 kW hybrid, being made. The makes and sizes are those of Quote
  Maker's own list (Waaree 580 W, Deye 5 kW hybrid, Deye 5.12 kWh), not the 540 W panel of the PDF samples. The
  prices, the dates and the staff names are sample figures.
- **The system rows are the PDF's rows.** The screens read `parts()` of `quote/gen/qdata.py`, and the PDF pages
  inside the screens are the real pages of `quote/gen/qpages.py`, drawn small (`mini`). So a screen and its PDF
  cannot say different things. The approved PDF samples are not touched: `option_b()` sets the quote for the
  length of one call and puts the sample back.
- **The warranty band inside the screens is filled** with Quote Maker's own figures (the HDG structure 10 years,
  the Deye battery 10 years), because a screen shows a quote as it would go out. The approved PDF samples still
  leave them open until he confirms the years.
- **WhatsApp buttons** carry his WhatsApp icon unchanged, on the green main button too.
- **A number with a hyphen is not set in tabular figures.** In Inter they stretch the hyphen until it reads as a
  dash ("26 - 27"). Prices keep tabular figures.
- **Noticed for the PDF, to fix when it is built (piece Q3):** a size with two decimals (5.22 kW) is wider than
  the samples' 5.4, and on page 1 of a hybrid quote the line under it then takes two lines. The figure must
  shrink to fit, as the customer's name already does.
- **The generator.** `build.py` loads `b_quotemaker.py`, and lets a board ask for one more font (`head`: the
  PDF's Poppins). `shot.py` skips what is inside a small PDF page (`data-clip`) when it looks for cut or stray
  text. For the canvas, build with `QUOTE_LOGO` and `QUOTE_WA` set to the two upload links, as for the quote
  boards; without them the two pictures are read from the repository, which is right for checking only.
- **Checked:** all nine render with nothing cut and nothing outside its frame, and each was looked at.

Open, for his word: the flow; the number (STG/Q/26-27/0124, then -B and Rev 2) and leaving out Quote Maker's R
and C letter; the four doors for products; the PDF live on the PC. Needed: the starting list of products, and
Quote Maker's last quote number of this year.

## The quote maker, second round: one quote at a visit or not, who makes it and by when (26 Nov 2026, request R53, shown, waiting for his word)

He said the office does not decide the inverter, asked whether the requirement and the quote are different forms
at a visit and away from one, wanted the quote work kept by the executive with a due time or sent to the office
(24 hours by default, urgent such as 6 or 2 hours), and switched off-grid off for now. The rules are in
`docs/leads-visits-quotes.md`, section 20, "At a visit or not". Three new boards stand in a new top row of the page
"Quote maker: draft" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemaker); the first draft moved down 1,600 px, its places kept.

| Board | What it shows |
| --- | --- |
| `QuoteWhen` | One quote screen, at a visit or not: the two halves, the two ways in, who makes the quote and by when, no part left to the office, off-grid being built |
| `QuoteMeetingEnd`, phone | End the meeting at a visit: the requirement (the quote's top half) and the photos done, then the quote three ways, with "I finish it later" chosen and its due tiles |
| `QuoteWho`, phone | Finish later away from a visit: I finish it, or the office makes it, chosen, with its due tiles (24 hours, 6 hours, 2 hours, each with the time it gives), a note and who sends |

Changed on the first draft's boards: `QuotePick` has no Office decides and says that Arka picks the inverter
("Arka's pick"); `QuoteBuild` and `QuoteBuildWindows` show Off-grid greyed with "Being built", the inverter row with
Auto, and Finish later in place of To the office; `QuoteBuild`'s customer card says how he pays; `QuoteFile` offers no
off-grid option and says when the draft is due; `QuoteFlow`'s three boxes are "Every part: pick it or type it",
"Arka works it out" (the inverter first) and "Who makes the quote".

- **Due tiles** (`due_tile` in `leads/gen/b_quotemaker.py`): what the choice is over the time it gives. The sample
  times are worked out from Thursday 4:31 pm with office hours 10 am to 7 pm: 24 hours is Fri 4:31 pm, 6 office
  hours Fri 1:31 pm, 2 office hours today 6:31 pm.
- **The off-grid switch** (`type_seg`, `w_type_toggle`): a disabled third segment in quiet grey with "Being built"
  in amber. It cannot be picked.
- **Checked:** the eight boards render with nothing cut and nothing outside its frame; each was looked at. No
  frame on the page covers another.

Open, for his word: the defaults (his own task today 7 pm, the office 24 hours, urgent 6 or 2 hours, hours that
skip closed time) and the flow; then the build starts.

## Last seen as a map, and live location (1 Dec 2026, request R89, shown, waiting for his word)

The screens of `docs/attendance-leave-and-live.md`, section 2, in `live/` (PNG and canvas files), drawn by
`leads/gen/b_live.py`. Not on the canvas yet. `live/LiveSheet.png` shows the five phone screens side by side.

| Board | What it is |
| --- | --- |
| `LiveMap` | Last seen on the phone, Map: the CEO's map with Live on, a pin for each office phone, the people as rows in a sheet |
| `LivePerson` | One person, live: the day's trail, the live tail, three figures (speed, accuracy, battery), Call, Open in Maps, the stops |
| `LiveSilent` | A silent phone: since when, the last position, the reason, the battery then |
| `TrailDay` | The trail as the manager and the telecaller see it: Last seen, the day on a map, the stops. No live |
| `LiveSettings` | Settings, Location: the switch Live location, the trail's step, each office phone as Ready or Fix |
| `LivePins` | The pin and its six states |
| `LiveWindows` | Last seen as a map on the PC |

Rules of these boards:

- The map is a sketch of our own (`Map` in `b_live.py`) that stands in for OpenStreetMap's; the app's map carries
  the credit line "© OpenStreetMap" in its corner.
- A person on the map keeps the initials, as everywhere. The ring says the state and always comes with its word:
  green filled is live, a green ring is the last seen position, a red ring is Silent, grey filled is after
  check-out, an amber ring with a mark is a fake GPS.
- The trail between two 10-minute positions is dotted, because the road between them is not known. The live tail
  is a solid line. Stops are numbered ink discs, the same numbers as in the list.
- Three figures with plain words, one main button (Call), Open in Maps beside it. No helper sentences.

## The simple quote: pages 1 and 2, final for now (1 Dec 2026, requests R73 to R85)

On 1 Dec Bharat found the front page of the Sunlit quote too much to digest and asked for a simple quote. After
twelve rounds he said at 3:56 pm: "finalize these 2 pages for the quote design for now". This design takes the
place of the short quote above for a new quote. It is a design only: the app's PDF follows it when he says so.
The pages are in `quote/simple/`, drawn by `quote/gen/qsimple.py` from the samples in `quote/gen/qdata.py`.

| File | What it shows |
| --- | --- |
| `Simple1.png`, `Simple1-hybrid.png` | Page 1, version A (side by side), a home quote: on-grid and hybrid |
| `Simple1-C.png`, `Simple1-C-hybrid.png` | Page 1, version C (the price inside the table) |
| `Commercial1.png`, `Commercial1-C.png` | Page 1 for a commercial site, versions A and C: no subsidy, no picture |
| `Simple2.png`, `Simple2-hybrid.png` | Page 2: the six steps, how he pays us, Ready to book, the terms |
| `Simple-quote.png`, `Simple-versions.png`, `Commercial-versions.png` | Sheets: the two pages; the two versions side by side |
| `Sketch3.png` | A rough sketch of the optional page 3 (not final: `docs/testing-notes.md`, note 136) |

**Page 1**

- The head: the S7 logo (`design/stg-logo-s7.svg`), QUOTATION, the number, the date and valid until.
- The customer's name and area in dark type; at the right the kW in forest green with two soft tags, the kind
  of system (On-grid, Hybrid) and the segment (Residential, Commercial). A home quote has the app's 3D home
  beside the kW; a commercial quote has no picture.
- What we install: one table, a forest head and rows that alternate. Every row in one order: the part, its make,
  its specification, its quantity. Only parts, no services. JSW is the make of the ZAM and hot-dip structures;
  the cables are "Havells and Polycab" and their quantity is "As needed" or the lengths typed, AC then DC;
  "ACDB & DCDB" names one make, the quote's own; the earthing's make is the kind of rod.
- Version A: under the table, the warranty at the left and the price at the right, two short lists in plain
  type. Version C: the table ends with the price on cream, and the warranty is one line with the tick shield.
  Which version a quote uses is a choice in the app (note 126).
- The money words, a rule (note 124): "You pay us, with GST and fitting" is the full price and the strongest
  figure; "Subsidy, comes back to your bank"; the net cost is on gold, named "Net cost after the subsidy", and is
  never the bigger figure. With no subsidy the price is one figure on gold and the word subsidy is not on the page.

**Page 2**

- "You book. We do the rest." and the six step cards with the app's 3D pictures, as approved on 26 Nov.
- How you pay us: three soft tiles under the three columns of steps, each with its 3D picture (coin, box, tick),
  the share (35%, 50%, 15%) and when it is due. No amounts.
- Ready to book: the person picked in the quote form (the sales executive's picture, name and number) or the
  office number with the phone, and the Call and WhatsApp buttons.
- The terms as small print: only what binds.

**Rules he set on the way**

- Sunlit's green on a quote is the Sunlit card's forest, #2E7D32, flat (rule 2 above).
- Nothing that is filler: every row, line and picture must tell the customer something he needs
  (`docs/HANDOVER.md`, section 9). No sentences under figures, no lists of papers, no drawings of our own.
- The step cards of page 2 keep their size.

Open: page 2 for a commercial site (its steps name the PM Surya Ghar registration and the subsidy); whether a
commercial quote shows the GST apart; the earthing rod's maker; page 3. Answered on 1 Dec, 10:40 pm (request
R86): the hot-dip structure's warranty is 15 years for now, and a quote with it shows "JSW hot-dip structure,
15 years" with its warranties.

## After the Build 20 test: one talk, one entry, and the day on the map (3 Dec 2026, request R93, shown, waiting for his word)

The screens of `docs/leads-visits-quotes.md`, section 26, in `followup/`, and of
`docs/attendance-leave-and-live.md`, section 4, in `live/`; all drawn by `leads/gen/b_followup.py`. Proposed, no
code. Not on the canvas yet.

| Board | What it is |
| --- | --- |
| `followup/LeadPageCompare` | The lead page on the phone, today beside proposed, with a number on each part of today's page and where it goes. Today's side is the app's own screenshot of Build 20 (`followup/today-lead-page-build20.png`). PNG only |
| `followup/LeadPage2` | The proposed lead page on the phone: the name with one quiet line, Next action with two buttons (the action, and Log), the card Where it stands, the other three actions, Progress as one strip, then the Activity |
| `followup/LogSheet` | The one Log sheet in four frames: what happened (Talked, No answer, Not today, Note only); Talked with the four parts and Saves as; Not today; what an entry leaves (one row in the Activity, the card Where it stands) |
| `live/DayMap` | A person's day on the map: the stops, each visit's trip as one line, one pin for the time picked on the time bar, the day as a list of stops and trips |

Rules of these boards:

- An entry reads the same everywhere: where the customer stands in bold, then Concern, Promised and Next with
  their labels in the quiet colour. The customer's own words are one quiet line with a rule at its left, never a
  grey box.
- The Next action card holds the action's own button and Log, and nothing else. The row under the cards holds
  the other three of Call, WhatsApp, Visit and Quote, so no action is on the page twice.
- Nothing stands under the name but one quiet line (the lead code, the area, the size). The rating is its picture
  beside the name.
- On the compare board the dashed line is the end of a 390 by 844 phone screen. The Activity's tabs start at
  1308 px today and at 630 px proposed (measured on the two pages).
- On the day's map nothing joins two stored positions. A solid line is a visit's trip only. The time bar marks
  stops as ink blocks and trips as a green line; its thumb carries the time picked.

To change them: edit `leads/gen/b_followup.py`, then `ARKA_OUT=<a folder> python3 build.py` and
`python3 shot.py LeadPage2 LeadPageCompare LogSheet DayMap`, and copy the files back (the compare PNG is saved
with 256 colours to keep it small).
