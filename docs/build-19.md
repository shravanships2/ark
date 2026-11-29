# Build 19: the leads workflow of sections 23 and 24, the bugs, the new demo story and the update

Asked on 29 Nov 2026, 4:02 pm (request R72): "fix our arka only for now: analyze and fix our arka bugs, create a
mock data instead of the old one that goes with our new updated app, work on the workflow of the leads and whatever
I have told, and the update from the app is not working". Built on the `build19` branch, piece by piece.

The spec: `docs/leads-visits-quotes.md`, section 23 (less on the screens; Part B replaced by section 24) and
section 24 (the next action redesigned: Arka plans, people report; Hand back in place of Help), with his yes of
29 Nov (request R70, "yeah make guardrails"). Notes 93 to 98 of `docs/testing-notes.md`.

| Piece | What | State |
| --- | --- | --- |
| U | The update inside the app: the server function `release` reads the newest build of the private repository with the repository secret `RELEASES_TOKEN` (GitHub's public API answered 404, so no update was ever offered); the signed download links are read again just before the download. Needs his two steps (A: the signing key secrets; B: the token) | Done (a729bfc); his steps wait |
| D | The rules in the database (`20261129120000_build19_next_action.sql`): a call under the minimum talk time (Settings, Sales, 20 seconds) is never Connected (`too_short`); the plan decides the type of the next step, another type only for the CEO (`plan_decides`); a replacement without an outcome Arka saw keeps the old due day and is a move by us, once; a typed site visit is a note; an office visit is a talk only when the person was checked in at the office that day; a typed talk sets the customer's day but does not close a lead | Done (150541e) |
| H | Hand back to Anjali (`lead_hand_back`): Take it (the lead is hers at once, with a call on her day and the reason) or Try once (one round of calls; the lead stays his). Counted on the scorecard | Done |
| R | The rescue flood of Build 18 (note 95, 8 help requests at once) fixed: the rescue help requests close, and once a day the follow-ups that turned 2 working days late give one notice to their owner and one to Anjali; they show on her list Late with the team with Take back and Remind | Done |
| A | The app: the next action card says "Call Pooja", the step in a few words, whose only when not yours, the step's button and Can't today (the customer asked after a talk, else Call first; my day is full once; waiting on our side; Hand back; Change the step only for the CEO); the outcome sheet takes the plan's step (no Change for others) and offers no Connected for a call under 20 seconds; Hand back in the lead's More menu in place of Ask for help | Done (9af19ac) |
| C | Less on the screens (section 23, Part A): the Leads rows with the name whole, the rating's picture only, the due in a word or two, the next step in 2 to 4 words, no pay way or last note; My Day rows titled with the customer, late in a word ("32d late"), filter chips that scroll sideways with counts, the summary "14 to do · 14 late"; the CEO named Shravan | Done |
| S | The scorecard gains Handed back | Done |
| M | A new demo story for the new workflow (where the customer stands, Collect the booking, a follow-up moved once, two follow-ups for Late with the team, Take it and Try once, the week's spot checks) | Done (1deee0c) |
| G | Share to Arka for WhatsApp chats, device health, a backup for the Quote desk (from Build 18) | Not in this build |
| W | Merge, release, the Build 19 test list, reload the demo data on the test database | |

**Not in this build:** G1 to G3 above; the WhatsApp playbook on each step (section 22, row 8); the no-answer strip
with Undo in place of the outcome sheet after an unanswered call (section 24, first row; the sheet already picks No
answer for a call under 20 seconds); hiding the Jobs sample tasks from My Day (waits for his answer).

**Checks:** database tests 1108 pass (25 new); `rpc_check.py` 155 calls, 0 problems; the Check workflow (analyze,
unit tests, the screenshots `lead_cant_today_phone` and `lead_hand_back_phone`).
