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
  Fonts, so they render on the canvas, not from this folder. `canvas.json` is the canvas layout.
- At the start of Build 16, render each board to PNG (phone boards 390 px wide, Windows 1366 px) next to its
  HTML, so `tool/compare.py` can compare screenshots with them.
- From Build 16 on these win over `design/css/arka-ui.css` and the 1 Nov boards on colour, type, cards and
  icons. The 1 Nov boards still give the layout and content of the screens not redrawn here.
- The rules in short are in `docs/HANDOVER.md`, section 5. Names and numbers in the boards are samples.
