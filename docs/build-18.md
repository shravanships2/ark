# Build 18: the follow-up rules, the look fixes and the quote list

Asked on 29 Nov 2026, 1:08 pm (request R68): build the app with the agreed notes and terms for the leads, the C1
app icon without the sun, the panels and inverters he listed, a quote made straight from the Quotes page, and one
release so he can see the phone take the update. Built on the `build18` branch, piece by piece; each piece is
committed with its checks before the next.

The spec: `docs/leads-visits-quotes.md`, sections 21 (follow-ups that cannot be gamed) and 22 (gaps found
walking the workflow, rows 1 to 3 with this build), and `docs/testing-notes.md`, notes 85 to 92.

| Piece | What | State |
| --- | --- | --- |
| L | The tab bar fits its labels on a phone with three navigation buttons (note 91); the file folder on the Jobs tab (note 90); the app icon, a white letter A on green with no sun (note 92), made by `tool/app_icons.py` from `design/new-look/art3d/app-icon*.svg` with a one colour layer for themed icons; the late line names the customer first | Done (0866e71) |
| Q1 | Only his panels and inverters are offered (`20261129100000_build18_products.sql`); Deye on-grid 10 years up to 10 kW and 8 above; ZAM 25 years; kits on the Waaree 585 W; cables read "Havells and Polycab" | Done (64ccbd7) |
| Q2 | New quote on the Quotes page (PC) and the Quote desk (phone): pick a lead or add a new customer, then the quote file opens on a new option | Done (2a89acb) |
| Q3 | With no subsidy the PDF no longer promises the PM Surya Ghar registration (note 87). The new logo waits for his answer: which logo | Steps done; logo waits |
| F1 | The due day stays on every follow-up; four ways to move (the customer asked, after a conversation; my day is full, once, to the next working day; waiting on our side; not reachable is a try) | Done (0f8482b, 0600425) |
| F2 | A try counts only when Arka sees it; typed logs go 24 hours back at most | Done |
| F3 | Our silence never cools a lead | Done |
| F4 | Not now and the customer's close reasons need a conversation in the last 7 days | Done |
| F5 | The eight picks of where the customer stands; Collect the booking (the photos of the papers wait: they go into the job's documents, and Jobs are on hold) | Done |
| F6 | Late since the due day; the rescue call for Anjali after 2 working days | Done |
| F7 | Spot checks and the Monday scorecard | Done (d3bcf24) |
| G1 | Share to Arka for WhatsApp chats | Moved to Build 19 |
| G2 | Device health: each phone's last call log sync | Moved to Build 19 |
| G3 | A backup for the Quote desk | Moved to Build 19 |
| H | Merge, release, the Build 18 test list | |

**One switch.** Settings, Sales, `crm.follow_ups.on` (on) turns the follow-up rules off, and Arka works as before:
a way back if the rules prove too tight in practice ("if logging gets painful, people stop logging"). The numbers
are in Settings, Sales, Follow-up rules; the switch itself is in the database for now.

**Moved to Build 19, to release now** (he wants to see the phone take the update): G1 Share to Arka for WhatsApp
chats, G2 device health (late does not yet wait while a phone is out of sync), G3 the Quote desk backup.

**Checks:** database tests 1083 pass (46 new); `rpc_check.py` 151 calls, 0 problems; the Check workflow green
(analyze, unit tests, screenshots: `scorecard_windows`, `scorecard_phone`, `spot_check_sheet_phone`, the eight picks
in `app_leads_call_said_phone`).
