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
  Fonts, so they render on the canvas, not from this folder. `canvas.json` is the canvas layout (both
  pages: "The look and jobs" and "Leads and the rest").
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
