# Build 20: everything on the list, from notes 101 to 151

Asked on 1 Dec 2026, 11:47 pm (request R90): "like bro have code like agra or up or something like some one letter
or something then yeah otherwise yes to everything from my side build the app now with all the things in the list".
It lifts the rule of request R74 (only design, just note) and approves every default still open. Built on the branch
`check/b20`, piece by piece, one release at the end.

The specs: notes 101 to 151 of `docs/testing-notes.md`; `docs/leads-visits-quotes.md`, section 25 (after the visit,
approved 1 Dec, request R87); `docs/attendance-leave-and-live.md` (leave, approved at R89; live location, his decisions
of R88 and R89); the quote design of `design/new-look/quote/` (pages 1 and 2, finalised 1 Dec, request R85).

**His answers in R90, taken as decided:** the lead code is two letters for Agra and a running number, AG1001 on; the
letters are a setting and the number alone finds the lead. Every default still open stands: on live location the CEO
alone sees the phones after check-out, a phone that is not ready can still check in (he gets a notice), and a silent
phone is a notice after 20 minutes in office hours; on leave Anjali's backup is the CEO, half days are allowed, the
reasons are Sick, Personal, Family and Out of town, up to 15 days in one request; the seven map boards are approved.

| Piece | What | State |
| --- | --- | --- |
| P | The office pin at Shastripuram, 27.198554, 77.933763, with 100 m around it (note 101) | Done (d8946e1) |
| W1 | WhatsApp sends the quote PDF with the message (note 102) | Done (a4c74c8) |
| S | My Day puts the day's work first; the spot checks are one row after it, with their list behind (note 103) | Done (e664be2) |
| H | The hand pointer on every tap on Windows: `ArkaTap` in the design system, and a test that keeps it (note 104) | Done (ff57c83) |
| O | Remove an option never sent, or withdraw a sent one with a reason (`quote_option_remove`, note 106) | Done (a09e350) |
| C | The lead code: AG and a running number (`leads.code`, setting `crm.lead_code_letters`), searched by its number alone (note 151) | Done (6d89968) |
| V | After the visit (section 25): the feedback call (`visit_feedback`, Went well, Has a concern, Did not happen, No answer), the brief and the two views on the lead, Talked today before a call, Ask for a cover call (in place of Hand back), cover calls by themselves for follow-ups 2 working days late, Give up the lead, the concern and the disputed visit on Needs attention, the scorecard (covers, given up, not done), spot checks for typed talks only, Settings, Sales (After the visit, the lead code). The feedback call is never the lead's next action | Done (8efac75, b636d1a) |
| L | Leave: Ask for leave and Put on leave, the approval, On leave in attendance and the pickers, the cover from the morning, the visits of those days listed at approval, Anjali's leave to the CEO | |
| Q | The quote PDF and form in the simple design: pages 1 (versions A and C, home and commercial) and 2; the contact on the quote; ACDB & DCDB of one make with a default and a list in Settings; cable lengths; earthing GI or copper bonded at 1, 2 or 3 m; residential or commercial; the front page version in Settings and the form; the page order and which pages show; the new logo; hot dip 15 years | |
| R | The responsive pass: no tab or label cut on narrow screens (note 105) | |
| G | Live location, Step 1 (the base: a location service of its own with its restarts, a key made on the phone, one position every 10 minutes, the phone check, the mocked flag and the battery) and Step 2 (live for the CEO only: the right `location.live`, the Live location switch, the map from the design system, the 7 boards of `design/new-look/live/`) | |
| X | Merge, release, the Build 20 test list, reload the demo data on the test database | |

**Not in this build:** page 3 of the quote (waits for his points and photos); whether the app's green moves to the
quote's forest green (note 123, his choice); Google Maps location sharing (not app work); the pair model and rows 1 to 3
of section 22; Arka 2. Off-grid (note 117) is decided once the quote code is read.

**Checks so far:** database tests 1163 pass; `rpc_check.py` 159 calls, 0 problems.
