# Arka: testing notes

The notes from Bharat's checks, kept until each one is fixed or decided. The live copy is the "Testing
notes" section under the Build plan in the product doc (https://claude.ai/artifact/GETLtEN6HWSGm3uXrrM7Td).
Build 14 (11 Nov 2026) builds every note below that needed a change; each waits for Bharat's check on the
test build, with the list at the end.

Working rule (Bharat, 2 Nov 2026): his words describe the problem, not the spec. Each note is answered with an
engineered solution in standard trade, banking and CRM terms, not taken literally.

## Build 13, 2 Nov 2026: first checks as the CEO and as Anjali

Still to check: Aryan, Akansha, Pankaj, Saurav, Shravan (Manager), and the CEO's last checks.

Works as checked: the profile photo; adding, removing and ticking roles; giving a person a role and taking
it back; adding a person and turning off the login; giving a step to Saurav; adding a step for Anjali;
every lead and job for the CEO; Anjali's check-in; a lead given to Aryan and moved to Gaurav; People read
only for Anjali.

| # | Where | What Bharat found or asked | What it needs | Status |
| --- | --- | --- | --- | --- |
| 1 | Roles and Settings (CEO) | Can one person hold several roles? | Yes: open the person, switch on more roles, Save; they get the rights of all of them | Answered |
| 2 | Roles (CEO), Jobs (Anjali) | Jobs turned off for the Telecaller, but Anjali still opens jobs | Everyone sees the jobs they are on, and Anjali is the telecaller on every demo job. Decide: a tick that keeps a role out of Jobs altogether, or hide only the job pages while she keeps the status line on her leads | Built in Build 14, to check |
| 3 | Roles (CEO) | Every job unticked on Owner, then no jobs at all | Lock Every job, Every lead and All money on the owner role, like People and Settings. Until then, tick Every job again | Built in Build 14, to check |
| 4 | People (CEO) | Delete a person, typing a word to confirm | Delete with the person's name typed to confirm. Decide for people with past work: hide them and keep their name on the history, or allow delete only with no work | Built in Build 14, to check |
| 5 | Steps of each stage (CEO) | Could not change a step from Ask to Do while editing | The kind (Do, Check, Ask) on the edit sheet too; decide whether Arka's own steps may change kind | Built in Build 14, to check |
| 6 | Money on loan jobs | A loan job can have a token or an amount above what the bank releases; keep it simple | Already the plan: at Won the bank amount is entered; the customer pays the token and the balance above the loan before dispatch, and the bank pays in two parts. Check it on Rajendra Prasad Bhatt's job | Answered |
| 7 | Check-in (Anjali) | The place reads "Phone location", not the real place; at the office it should say Office | The office pin and radius in Settings, brought forward from 3e. Then an office check-in reads "Office, Sanjay Place", and an away one shows the area from the phone's own address lookup (no paid map) | Built in Build 14, to check |
| 8 | Add a lead (Anjali) | A known number: the warning sits at the bottom, needs scrolling, has unclear words and opened nothing | A sheet that comes up at once and stays until tapped: "9837010001 already has a lead: Rakesh Agarwal, with Aryan", with Open that lead and Change the number | Built in Build 14, to check |
| 9 | Visits (Anjali) | What does "pencilled in" mean? | A visit held in a slot for an executive, not yet confirmed with him. Use plain words in the app: "Held for Aryan, not confirmed yet" | Built in Build 14, to check |
| 10 | Lead page (Anjali) | After moving the next step to tomorrow, before the visit, Anjali still sees the log call option | The call before the visit goes to the executive's My Day, as decided; the lead page offers the log call option to everyone who works the lead. Decide: Anjali logs a call only with her own call task or a help request; otherwise the page shows what is next and whose it is | Built in Build 14, to check |
| 11 | My Day (Anjali) | The tabs (All and the rest) need a refresh to show the latest | My Day reloads itself when opened, on a tab change and when something changes | Built in Build 14, to check |
| 12 | My Day (everyone) | Each task should say whether it comes from a lead or a job | A small tag on each task: Lead with the name, or Job with the job number | Built in Build 14, to check |

## 2 Nov 2026, 2:23 pm to 2:42 pm: Bharat's messages after the checks

| # | Where | What Bharat found or asked | What it needs | Status |
| --- | --- | --- | --- | --- |
| 13 | Money on a job (own funds and loan) | Record any amount received and say what it is: a token, an advance, an amount above the loan. Engineered, not a step for each payment | A receipts ledger per job. Every amount received is one receipt with its type, payer, mode and reference, allocated to the job's payment schedule; money above what is due stays as a credit or is refunded. The payment steps (token, 50% before dispatch, the balance, the last 15%) leave the step list and become milestones that clear themselves. Detail below | Built in Build 14, to check |
| 14 | Lead page, My Day and Home (everyone) | After logging a call, the change shows only after a refresh | Found in the code: a saved call refreshes the lead page and the lead lists, but My Day and Home keep their own copy until their 5-minute reload or a pull, and nothing updates when another phone saves. Fix: a live change feed (Supabase Realtime) on tasks, calls, visits and steps, so every open screen on every device updates within seconds. Settles note 11 too | Built in Build 14, to check |
| 15 | Job steps, DISCOM approval (Pankaj) | Load enhancement or a name change is needed only on some jobs, and Pankaj goes to the Torrent office for both | Today one optional step, "Fix tasks if needed", sits with Akansha. Split it into two conditional steps owned by Pankaj: Name correction (the bill is not in the applicant's name) and Load enhancement (the sanctioned load is below the planned kW). Arka adds them when the connection card shows the mismatch, caught at the lead stage so the work starts at booking instead of after the feasibility check; anyone can also add them by hand. Each keeps the application number and the fee receipt, and finishes with the new bill showing the corrected name or load. Applied for only after the token (booking), never before; before booking Arka only flags it | Built in Build 14, to check |
| 16 | Job steps, Net meter (Pankaj) | Pankaj pays the estimate at the Torrent office, photographs the receipt, then finishes the step | The Estimate paid step (already Pankaj's) asks for its proof before Done: the receipt photo, the estimate number, the amount and the date paid. The amount stays on the job as paid to the DISCOM. Works through note 18 | Built in Build 14, to check |
| 17 | Job steps (everyone) | A step marked done by a misclick: how to take it back, and when each step was done and with what | Three guards. Done opens a short confirm sheet that shows what the step needs, so one stray tap never finishes a step. For 10 seconds after Done an Undo bar shows, and the step's messages and next tasks wait out those seconds. After that, Reopen with a reason: the person who did it, while nothing after it has started; otherwise the owner or the manager. Every step shows its history: done by whom and when, with its photos and numbers, and each reopen with its reason | Built in Build 14, to check |
| 18 | Steps of each stage (CEO), job steps (everyone) | Some steps need photos, some need numbers, some need nothing; can any step take photos? | Each step gets its proof to finish, set in Steps of each stage: photos (how many, required or optional), a number with its unit (₹, kW, a meter number), text, a date or a pick from a list. The database refuses Done until the required proof is in, on every device. Any step can still take extra photos. Detail below | Built in Build 14, to check |
| 19 | The whole app | Fix the words and the names | One glossary that every screen follows: one term per idea, the standard trade or CRM word, and the PM Surya Ghar portal's own words where staff use the portal too. The first renames are in the table below | Built in Build 14, to check |
| 20 | Leads (everyone) | Rework the follow-up, the lead page, calling from the app, notes and call logs, the customer details and the history; propose before building | Proposal written: "Arka Leads rework: proposal" (https://claude.ai/artifact/WJP2v8Hy6UP1EkexN2Sz3t). The lead stages, the follow-up engine, calls placed from Arka and read back from the phone's call log, one outcome sheet instead of Note plus Log call, the customer details as cards, and a short history. It also settles notes 9, 10, 11 and 14. Approved on 2 Nov 2026; the lead screens are drawn next, then built in one go | Built in Build 14, to check |
| 21 | Leads (everyone) | A new lead comes to Anjali only; the owner and the manager see everything; others see a lead only once it is given to them | Lead access already works this way: Every lead for Shravan's two logins, the telecaller's own and unassigned leads, and for an executive only the leads he owns, helps on or has a task on. The build makes every incoming lead (website, IVR, Meta, added by hand) land with the telecaller and adds a database test that an executive cannot see it until it is given to him | Built in Build 14, to check |
| 22 | People (CEO), Leads and My Day (Anjali) | Switches so Anjali can watch Aryan's and Gaurav's leads, and separately their tasks, since tasks also come from jobs: on for now, off later if needed | Two switches on each person's page in People, both on for Anjali now. Watch the sales team's leads: every lead of the people who work leads, read only, with Remind, Help when asked and Give to someone else; off, a lead leaves her view after the hand-off and her numbers still count it. Watch the sales team's tasks: their tasks from leads and from jobs, their day and end of day report; a job task shows as one line (what, whose, when, which job), and opening the job still needs a Jobs right. New and unassigned leads stay with the Telecaller role, apart from both switches | Built in Build 14, to check |

### Notes 13, 18, 19 and 20 in detail

**13. The receipts ledger.** It builds on today's money lines and collections (payment_steps, collections): a
receipt gains a type, can be split across dues, or can wait as credit.

- **A receipt:** the amount, the date, who paid (customer, bank or other), how (cash, UPI, bank transfer,
  cheque, demand draft), the reference (UTR or cheque number), a photo, and who received it. A cheque counts
  once it clears.
- **Its type, what it is for:** Booking amount (token), Advance, Margin money (the customer's own share on a
  loan), Loan disbursement (first or second), Milestone payment, or Variation (extra work the customer agreed
  to, such as a raised structure or a longer cable run).
- **The payment schedule:** what the job is owed and when, made at Won from the payment plan. Own funds: the
  parts by stage. A loan: the customer's share, then the bank's two disbursements (70% first).
- **Allocation:** a receipt clears the oldest open due of its payer; a person can move it by hand.
- **More or less than planned:** money above the dues stays as credit for the next due, and a credit left at
  handover is refunded under the Refund right. If the bank releases less than planned, the gap moves to the
  customer's share and shows as due.
- **No edits, only reversals:** a wrong receipt is reversed with a reason and entered again. Every receipt has
  its number and a PDF to send on WhatsApp.
- **Gates read the ledger:** dispatch waits until the dues before dispatch are clear; nobody ticks a payment step.
- **The subsidy is not a receipt:** PM Surya Ghar pays it into the customer's own bank account, so Arka tracks
  the claim and never counts it as money in.

**18. Proof to finish a step.**

- **Kinds:** photos (with a minimum count), a number with its unit, text, a date, a pick from a list, yes or
  no; each required or optional.
- **Examples:** Estimate paid: the receipt photo, the estimate number, the amount, the date. Load enhancement:
  the application number, the fee receipt, the new sanctioned load in kW and a photo of the new bill. Install:
  the after photos (panels, inverter, earthing, ACDB and DCDB) and the inverter serial. Inspection and net
  meter: the net meter number and its photo.
- **Checked by the database:** Done is refused with the missing item named ("Needs the receipt photo") until
  it is in.
- **Photos** are shrunk on the phone before upload, like profile photos; site photos keep their time and GPS
  position.
- **Kept on the step's history** and shown on the job, so nobody has to ask for the estimate number again.

**19. The first renames.**

| Today | Becomes | Why |
| --- | --- | --- |
| Pencilled in | Tentative, then Confirmed | A visit held for an executive, not yet confirmed |
| Later | Nurture | The standard term for a lead to warm up later |
| Not a fit | Disqualified | The standard term |
| Interest dots | Lead score | The standard term |
| Next step (a date on the lead) | Next action | A task with an owner and a time |
| Not needed on this job | Not applicable, with a reason | Says why the step was skipped |
| if needed (on a step) | Optional | One word for one idea |
| Fix tasks (after the quality check) | Snags | The site word for faults found at the check |
| Token | Booking amount | What it is for, as on the receipt |
| The customer's balance above the loan | Margin money | The bank's own term |
| The bank's first and second payment | Loan disbursement 1 and 2 | The bank's own term |

**20. The proposal:** https://claude.ai/artifact/WJP2v8Hy6UP1EkexN2Sz3t. Its sections: the lead model and
stages, the follow-up engine, the call loop (calls from Arka read back from the call log; the history keeps
key events and folds unanswered tries), the screens (the lead page, the customer details as cards), what stays
and what changes, and the build order with the decisions to take.

Where each fix sits in the code: 3 roles editor (migration and role page); 4 people (staff_add family,
person page); 5 step sheet and recipe_step_update; 7 attendance settings, check-in place; 8 add a lead
(lead_add_screen); 9 and 10 lead page and visit words; 11 and 12 My Day; 13 payment_steps and collections,
the job's money page; 14 refreshAfterAction (lead_actions.dart), myDayProvider (my_day_repository.dart) and
a Realtime channel; 15 and 16 the step recipe (discom_fixes, estimate_paid) and the connection card; 17 and
18 the job steps (step done, a new step proof table) and the step sheet; 19 leads_words, jobs_words,
settings_words; 20 the leads module.

## Build 14, 11 Nov 2026: what to test

Before starting: install "Latest test build" on the phone and the PC; in GitHub, Actions, run "Load demo
data (test database only)" for the new demo story (Ritu Agrawal and her calls); on the phone, allow Calls
with leads and Notifications when asked, and in More, Calls on this phone, turn off battery saving for Arka.

| # | Log in as | Check | Notes |
| --- | --- | --- | --- |
| 1 | Aryan | Add a lead: it says it goes to Anjali first, and Aryan does not see it until Anjali gives it to him | 21 |
| 2 | Anjali | Leads opens as queues (Due now, New, Follow-ups, Visits, Nurture, All, Team); Aryan sees only My leads | 20, 21 |
| 3 | Anjali | Add a lead with a number Arka knows: the card at the top offers Open, Add this enquiry or Reopen | 8 |
| 4 | Aryan | Ritu Agrawal: the next action first, the stage card, the two tries folded into one line, the quote valid until 15 Nov, Details as cards | 20 |
| 5 | Aryan (phone) | Call from the lead page, talk 30 seconds, come back: the outcome sheet opens with the talk time; save Connected with the next action proposed | 20 |
| 6 | Aryan and Anjali | A saved call shows on the other device without a refresh, on the lead, My Day and Home | 11, 14 |
| 7 | Aryan | Log: the type comes first (Call, WhatsApp call, WhatsApp chat, Site visit, Office visit, Note); changing the next action asks why | 20 |
| 8 | Aryan (phone) | A call from the dialpad with Arka in the background: "Name, time. What happened?"; a call under 20 seconds asks nothing; a lead calling shows who it is; a missed call makes a call back task; a call with Arka closed shows "1 call to log" | 20 |
| 9 | Anjali | Aryan's leads read only, with Remind and Give to someone else; Shravan turns off Watch the sales team's leads on her page and they leave her view | 10, 22 |
| 10 | Anjali | Visits say Tentative or Confirmed; leads say Nurture and Disqualified | 9, 19 |
| 11 | Everyone | Each task on My Day has a Lead or Job tag | 12 |
| 12 | Anjali | A won lead shows "Won, Job 10xx, stage" and no job page opens | 2 |
| 13 | Pankaj | Estimate paid asks for the receipt photo, estimate number, amount and date before Done | 16, 18 |
| 14 | Saurav | After Done, Undo for 10 seconds; later Reopen with a reason; each step shows its history | 17 |
| 15 | Shravan | Won on a lead with a name mismatch or a short load gives Pankaj Name correction or Load enhancement at once; Add a step offers them by hand | 15 |
| 16 | Shravan | Money: Record a receipt with its type (Booking amount, Advance, Margin money, Loan disbursement), Reverse with a reason, the receipt PDF on WhatsApp; payment milestones clear themselves | 13 |
| 17 | Shravan (CEO) | The Owner role's five kept rights show a lock | 3 |
| 18 | Shravan (CEO) | Archive a person with the name typed and who takes the work; Delete only for someone with no history | 4 |
| 19 | Shravan (CEO) | Steps of each stage: change a team step's kind; add proof fields (photo, number, date) to a step | 5, 18 |
| 20 | Shravan (CEO) | Sales settings: cadences, time limits, quote validity, WhatsApp messages | 20 |
| 21 | Shravan, Anjali | Office pin: Set to where I am now at the office; check-in then says the office name, and away the area | 7 |
| 22 | Shravan | Gaurav as Aryan's backup: when Aryan has not checked in an hour after the start, his calls show on Gaurav's day | 20 |
| 23 | Shravan (PC) | Leads on Windows: the table with filters and Give to, the pipeline, Needs attention; the lead page in two columns | 20 |

## 11 Nov 2026: fixes for the next version (noted, not built yet)

| # | Where | What Bharat saw | Fix | Status |
| --- | --- | --- | --- | --- |
| 23 | Add a lead, lead history | "Every new lead reaches Anjali first" is said too loudly | The rule stays. Add a lead just says "Lead added"; the history line reads "Referral enquiry, given to Anjali", with no rule text | Built in Build 15 |
| 24 | Outcome sheet after a call | A Connected call on a new lead jumps straight to booking a visit | After Connected, one quick pick of what the customer said: wants a visit (opens the booking), thinking about it (follow-up call in 2 days), call later (asks the day), not interested (Nurture or Lost). The lower part is titled "Next follow-up" | Built in Build 15 |
| 25 | Lead page header and next action card | "not given yet" under the name says nothing; the bill shows twice; nothing says Change sets another follow-up | Name the missing thing in plain words, show the bill once, and give Change a short hint ("Set another time or type") | Built in Build 15 |
| 26 | Technical check (Pooja Mittal) | Stage says Survey done and the next action says make the quote, while the technical check by Saurav is still open and 8 days late; "Waiting on" names the wrong person | Most leads never need a technical check, so nothing changes for them. When one is asked it runs alongside and never blocks the quote (Saurav only confirms it can be done, or suggests something else). The next action stays the quote; the card adds one line for the open check (who, when, how late) and "Waiting on" names Saurav for it. A quote sent before the check is marked "Before technical check". If Saurav suggests a change, Aryan gets "Revise the quote" with Saurav's words. A late check goes to Needs attention in Saurav's name. The stepper keeps its short labels: at most a small wrench mark on Survey done while a check is open, no extra words | Built in Build 15 |
| 27 | Needs attention | When does something show there: at once, or after a day or two? | Today, after a grace time, not at once: a first call 30 office minutes after the lead came in, a follow-up 2 hours past due, a call 30 minutes without its outcome, a visit with no executive at its deadline; only a quote shows the moment it is past due. A person's own late work shows red in their My Day at once. To add: a limit for quotes and one for technical checks in Settings, Sales (proposed 1 working day each), next to the three that are there | Built in Build 15 |
| 28 | Lead page, queues | "Our delay" does not say whose | The tag names the person who holds the late task and how late: "Aryan, 2 days late". When the wait is on the customer: "Waiting on customer" | Built in Build 15 |
| 29 | Job page, People | Only Anjali and Aryan show on the job; where are the document coordinator, Pankaj and the installers (Saurav, Vishal, one more)? | Today the list shows who has worked on the job so far, and each stage's tasks go to the role's person when the stage comes; with several installers every installation task goes to the first one. To build: a Team section showing each stage's person ahead of time (Documents, DISCOM, Installation), and a pick of the installation lead for this job (Saurav, Vishal or another) by the owner or manager before dispatch, with the other installers added under him | Built in Build 15 |
| 30 | Quotes tab | Can every sent quotation be opened later? | Today Arka keeps each quote's record for good (number, size, kit, price, discount, sent when and how, valid until) but not the file itself. To build: attach the PDF or a photo when the quote is recorded; Open and Share on WhatsApp for every quote ever sent, on the Quotes tab | Built in Build 15 |
| 31 | Quote numbers | How to name a second or changed quotation without making it complicated | One number per lead, an option letter only when two choices go together, and a revision number when a sent one changes: Q-0118, Q-0118 A and Q-0118 B, Q-0118 R2. Arka writes what changed by comparing with the one before ("R2: 4 kW to 5 kW", "R2: structure changed", "R2: price changed"), nobody types it. The newest is Current, older ones say Replaced by R2, the chosen one says Booked | Built in Build 15 |
| 32 | Requirement and the quote task | How does the requirement turn into the quotation; the task says make the quote but its button says Requirement | Today: the requirement is what the customer wants, the quote task is the to-do; the task closes by itself once a quote is sent for every requirement line, the stage moves to Quote sent and the follow-ups start; a requirement changed later marks the old quote Revise. To build: one "Make the quote" flow in three short steps (confirm the requirement, filled from the survey; enter the quote and attach the file; send), the task showing where it stands ("Requirement saved, quote to send"), and a changed requirement bringing the task back as "Revise the quote" | Built in Build 15 |
| 33 | Notifications | A new lead or a missed call rings only while Arka is open or in the background | Real push notifications through Firebase (free): Anjali's phone rings for a new lead even when Arka is closed; the same for a missed call from a customer and a visit in 30 minutes. Everything else stays quiet | To build next |
| 34 | Leads entering by themselves | Meta lead forms and the website form typed in by hand | The website form and Meta lead forms drop straight into Anjali's list with the first call task | Waiting on the website |
| 35 | Quote at the site | The quote is made later as a task | Shravan locks the price list in Arka once; then Aryan can make the quote at the customer's house, or later, with the PDF made and sent from Arka. For far away customers and big commercial sites Anjali still makes a quote task for someone (Aryan, Shravan or the office queue), as today. Builds together with the Quote Maker module (sprint 3f) | Waiting on Bharat: lock the price list. Remind Bharat when the quote work starts |
| 36 | Documents before booking | Most customers do not book at the first visit, so should their documents be taken? | Take only the electricity bill photo before booking (it decides eligibility: name and sanctioned load). Aadhaar, PAN and the passbook only when the customer offers them, else at booking. Documents of leads that never book are erased after 12 months, as the privacy rules already say. Storage is not a worry: a bill photo is about 300 KB, so even 500 leads a month is about 150 MB, inside the free 1 GB | Built in Build 15 |
| 37 | DISCOM run (Pankaj) | Torrent and DVVNL work is done one task at a time | One DISCOM list of everything pending at each office (estimates to pay, corrections, feasibility, net meters, stamping), grouped by office by itself, with days waiting. Pankaj ticks what he will do on this trip, one task or many, and goes; each task is still done on its own with its proof. Each outside wait gets an expected number of days and turns red when over; Shravan sees the same list as "where jobs are stuck" | Replaced by 40, built in Build 15 |
| 38 | Installation calendar | Installation dates are promised without seeing who is free | A week view with one row per installation team (Saurav, Vishal and the third). Booking an installation picks a free day for a team, and a date is only promised once the material is set aside, so two jobs never land on one team the same day. Customer updates on WhatsApp at each stage come later with the WhatsApp work (sprint 3d) | Later |

## 12 Nov 2026: the job steps for Torrent and DVVNL (built in Build 15)

Bharat's process, laid over the steps Arka has today (Build 14), with his answers of 12 Nov, 11:48 pm, 13 Nov, 12:03 am and 13 Nov, 11:31 am (the net meter stage of both DISCOMs).
"Same" means as today. The names are proposed in proper terms and kept short. Anything marked "Asked"
waits for his answer (the list at the end); nothing here is guessed.

### Torrent

| Stage | Step, in order | Who | Change |
| --- | --- | --- | --- |
| 1 Booking | Site survey (only when booked on an estimate) | Sales executive | Same |
| 1 Booking | Booking amount received (receipt photo) | Sales executive | Same |
| 1 Booking | Customer documents scanned: Aadhaar, PAN, bill, passbook | Sales executive | Same |
| 1 Booking | Customer saves our WhatsApp updates number | Sales executive | Same |
| 1 Booking | Documents verified | Akansha | Same |
| 2 Registration | Registered on the PM Surya Ghar portal (application number) | Akansha | Same |
| 2 Registration | Name correction at the DISCOM (only when the bill is not in the applicant's name) | Pankaj | Moved here from DISCOM approval: after registration, before the agreement |
| 2 Registration | Load enhancement at the DISCOM (only when the sanctioned load is less than the plant) | Pankaj | Moved here, same place |
| 2 Registration | Agreement made | Akansha | Waits until the name correction or load enhancement is finished (the new bill in hand), when the job has one |
| 2 Registration | Agreement stamped at the DISCOM | Pankaj | Same |
| 2 Registration | Stamped agreement uploaded on the portal | Akansha | Same |
| 2 Registration | Feasibility report with the survey photos (bank quotation on loan jobs) | Akansha | Same |
| 2 Registration | Agreement approved from the consumer login (customer's one-time code) | Akansha | Same |
| 3 DISCOM approval | Technical feasibility approved by Torrent | Akansha (check) | Same. The old "Fix tasks if needed" step is removed for good |
| 4 Payment | 50% before dispatch (own funds) / Loan sanctioned, Margin money (bank loan) | Ledger, sales executive | Same |
| 5 Installation | Material dispatched; serial numbers scanned; installation done; checked by Pankaj; approved by the manager or owner; Work Completion Report (WCR) signed on loan jobs | as today | Same |
| 6 Net meter | DCR certificate number | Akansha | Same |
| 6 Net meter | Installation details uploaded on the portal, from the vendor login and the consumer login | Akansha | Same step as today; it covers both sides. The consumer login takes the customer's one-time code |
| 6 Net meter | Torrent survey | Pankaj (check) | A wait on Torrent: Torrent surveys the installed plant. Asked: how many days after the upload Torrent usually comes |
| 6 Net meter | Estimate paid at Torrent (receipt photo, estimate number, amount, date) | Pankaj | Now after the survey: the estimate comes about 4 to 5 days after the Torrent survey, and Pankaj pays it |
| 6 Net meter | Net meter or smart meter fitted by Torrent (meter number and photo) | Pankaj (check) | Torrent comes again about 4 to 5 days after the estimate is paid. Replaces "Inspection and net meter fitted" |
| 7 Solar ON | Plant switched on | Pankaj | Only after Torrent has fitted the meter |
| 7 Solar ON | JCR made | Akansha | New |
| 7 Solar ON | JCR submitted to Torrent | Pankaj | Moved here from Subsidy; was Akansha's, now Pankaj's |
| 7 Solar ON | Last 15% received | Ledger (clears by itself) | Moved before the handover |
| 7 Solar ON | Handover: warranty cards and the remaining papers, the customer signs | Pankaj | Was the installation lead's, now Pankaj's; only after the last 15% is received (own funds). Bank loan jobs: Bharat describes their process next |
| 7 Solar ON | Ask for referrals | Sales executive | Same |
| 8 Subsidy | Subsidy redeemed on the portal | Akansha | New. Starts when the JCR is submitted (does not wait for the handover): her first check is a week later; if the redeem option is not there yet, she sets the next check date, as every outside wait in Arka has |
| 8 Subsidy | Central subsidy (CFA) credited | Akansha (check) | Due 15 to 20 days after the redeem (today it counts 45 days from the stage) |
| 8 Subsidy | UP state subsidy credited | Akansha (check) | Checked 75 days after the central subsidy is credited (today it counts 90 days from the stage) |
| 9 Service | Job closed: payments and the first solar bill checked | Pankaj | Same |

### DVVNL: what is different

Stages 1 to 5 are the same as Torrent, and Pankaj does the name correction and load enhancement at DVVNL
too. From the net meter stage (Bharat, 13 Nov, 11:31 am): the file is made first, with every document on
the checklist collected or made, printed and ticked present, and handed to Pankaj; Pankaj takes it to the
Junior Engineer (JE) of DVVNL, who signs it; Pankaj then submits the signed file at DVVNL. DVVNL does not
survey the site afterwards, unlike Torrent. 15 days after the file is submitted, Akansha checks the portal
for the subsidy redeem option.

Bharat, 14 Nov: there is no estimate and no survey on DVVNL jobs. The file (the JCR and all) is signed by
the JE of the customer's own subdivision, so the customer is asked which subdivision they come under; the
signed file is then submitted at the division office at Kamla Nagar, where every DVVNL file of Agra goes.
The last 15% is collected before the handover, as on Torrent. In Arka the DVVNL file step asks for the
subdivision, the JE's signature is an outside task at that subdivision ("DVVNL Shahganj subdivision"),
and the submission one at "DVVNL division office, Kamla Nagar"; the submission ends the Net meter stage.

| Stage | Step, in order | Who | Change |
| --- | --- | --- | --- |
| 6 Net meter | DCR certificate number; installation details uploaded (vendor and consumer login) | Akansha | Same as Torrent |
| 6 Net meter | DVVNL file made and handed to Pankaj | Akansha | Replaces today's "DVVNL: the file by hand". Every document on the checklist below collected or made (from the PM Surya Ghar portal, made new, or received back), printed, and ticked present; the step is done when Pankaj has the file. The JCR is made here, as one of the documents |
| 6 Net meter | DVVNL file signed by the JE at the subdivision | Pankaj | New: Pankaj takes the file to the JE of the customer's subdivision (asked of the customer when the file is made), who signs it |
| 6 Net meter | Signed file submitted at DVVNL Kamla Nagar | Pankaj | New: at the division office at Kamla Nagar. No DVVNL survey follows; there is no "Torrent survey", estimate or "meter fitted by Torrent" step on DVVNL jobs |
| 6 Net meter | No estimate | | Settled 14 Nov: no estimate is paid on DVVNL jobs |
| 7 Solar ON | Plant switched on, last 15% received, handover with the warranty cards and remaining papers | Pankaj, ledger | Settled 14 Nov: as Torrent, the last 15% before the handover |
| 8 Subsidy | Subsidy redeemed on the portal, then the central and UP subsidy checks as Torrent | Akansha | Her first redeem check comes 15 days after the signed file is submitted (settled 13 Nov; it replaces "after the DVVNL survey") |

The DVVNL file (printed at the office):

| # | Document | Where it comes from |
| --- | --- | --- |
| 1 | JCR | Made by Akansha |
| 2 | E-token | Made by Akansha |
| 3 | Feasibility letter | The technical feasibility approval |
| 4 | Agreement | The stamped agreement (registration) |
| 5 | Aadhaar | The customer documents (booking) |
| 6 | Empanelment letter | Made by us; probably the same for every job. For now a checklist item; keeping one copy in Arka for every job comes later |
| 7 | DCR | The DCR certificate |
| 8 | Acknowledgement letter | Made by Akansha |
| 9 | Post photo | A photo of the site |
| 10 | Electricity bill | The customer documents (booking) |

### Still open (14 Nov)

1. Bank loan jobs: the first half is noted in "The bank loan job" below; what follows the bank's approval (and what the handover waits for) is still to come. Bharat, 14 Nov: the loan process will be corrected later; Build 15 keeps the defaults.
2. Torrent: how many days after the installation upload does Torrent usually come for its survey? (7 is taken.)
3. Settled 14 Nov: no estimate on DVVNL jobs; the file is signed at the customer's subdivision and submitted at Kamla Nagar; the last 15% before the handover. Bharat noted a small open point in the DVVNL process, kept as built until he describes it.

## 13 Nov 2026: outside work at the DISCOMs and banks (design noted, not built yet)

Bharat's question: how DISCOM and bank work is stacked without delaying it, how a task goes to someone
other than its usual person, and how a new problem (for example the bank finds something wrong in a
submitted loan file) becomes a task with an owner. Today Arka gives each step to a role or a person, lets
a task have helpers, and keeps a next check date only on the loan record; it cannot give one job's task
to another person, has no trip list, and has no way to record a problem on a step. The design below adds
those four things. It replaces note 37 (the DISCOM run), which is now part of note 40.

The map:

```
A task at a DISCOM or a bank
   owner by rule: DISCOM work = Pankaj; bank work = the executive who won the lead
   -> the owner does it, or gives it to someone (39), or adds it to a trip (40)

After it is submitted, it becomes a wait
   who we wait on, since when, the next check date, one owner (41)
   -> on the check date: Done | Still waiting (new date) | Issue

An issue (42)
   what is wrong, who fixes it, by when; its step goes on hold
   -> the fixer's task -> Resolved -> back to the owner: submit again, new check date
```

| # | What | How it works | Status |
| --- | --- | --- | --- |
| 39 | Give a task to someone else | The owner by rule stays the default: DISCOM tasks go to Pankaj, bank tasks to the executive who won the lead (in Settings this switches to a bank coordinator in one place once one is hired). For the rare case, any outside task has "Give to": pick the person, tap one reason from a short list (already going there, free today, the usual person is away, the usual person is busy, knows the officer, other), with nothing to type, and choose "only this task" or "all open bank tasks of this job" (or all DISCOM tasks of this job). Who can give: holders of the new right "Give tasks and plan trips": the Document coordinator role (so she can run things when the manager is away), the Operations manager and the CEO. The task moves to the new person's My Day, the earlier owner is told, and the job's history keeps who gave it and why. Other jobs keep the usual rule. "Add a helper" stays for when the task remains yours and someone only assists | Built in Build 15 |
| 40 | Outside work list and trips (replaces 37) | Each person has one Outside work list of their open tasks that happen somewhere else, grouped by place by itself: Torrent office, DVVNL office, each bank branch, and the portals (PM Surya Ghar, JanSamarth) for work done on a screen. Each row: the customer and job, what to do, what to carry (the file, the estimate amount), days waiting and the do-by date. "Plan a trip" ticks one task or many for a place and shows one carry list for all of them; each task is still finished on its own with its proof, and one not finished keeps its reason and a new date. The rule that keeps stacking from causing delay: pull forward, never hold back. A task never waits for a trip; on its do-by date it is in My Day on its own. Stacking only adds tasks that are not due yet to a trip that is happening anyway: when one task at a place is due, My Day says what else is open there ("2 more at Torrent, take them along?"). Across people: each person stacks their own tasks; the Document coordinator role, the Operations manager and the CEO (the same right as note 39) can plan a trip for anyone and put other people's open tasks at that place on it, which gives those tasks for that trip as in note 39. Shravan sees the same list for everyone as "where jobs are stuck", by place, with days waiting | Built in Build 15 |
| 41 | Every outside wait has a next check date | After a file or request is submitted, the step becomes a wait: who we wait on (the office or branch, with the officer's name and phone where known), since when, the expected days, and a next check date owned by one person. On that date the check is a task in My Day ("Call SBI about the Sharma loan"). The check ends in one of three ways: Done (the job moves on), Still waiting (a new check date and a line on what was said), or Issue (note 42). A wait past its expected days turns red and goes to Needs attention under its owner's name | Built in Build 15 |
| 42 | Issues: a problem found at the bank, the DISCOM or the portal | From any step or check, "Report an issue": the source (bank query, DISCOM objection, portal rejection, customer, our own mistake), a type from a short list (document missing, document wrong, eligibility or CIBIL, co-applicant needed, lower amount sanctioned, dues on the connection, other), a line in the person's own words, a photo if there is one, who fixes it and by when. The fixer is proposed from the type (a missing document goes to the executive who gets it from the customer, a wrong upload to Akansha) and can be changed with Give to. While the issue is open its step shows "On hold: issue open" and cannot be marked done, the job page shows the issue with its owner and age, and the fixer has it as a task in My Day. When the fixer marks it Resolved (with a note or photo), the step's owner is told and gets the next task: submit again or check again, with a new check date. The job's history keeps each issue: raised by, what, fixed by, and how long it held the job, and that time counts against whoever it waited on (the fixer, the customer or the bank), not against the step's owner. A small issue can be marked "does not hold the step". Later Shravan can see which issue types repeat most | Built in Build 15 |

Settled on 13 Nov: giving a task and putting someone else's task on a trip are done by the Document
coordinator role, the Operations manager and the CEO, with a one-tap reason. Default kept: an issue holds its
step unless marked small.

## 13 Nov 2026: roles and their powers (noted, not built yet)

Today's roles: Owner (Shravan (CEO)), Manager (Shravan (Manager)), Telecaller, Sales executive, Document
coordinator, Inventory manager, Installation lead, Installer, Bank coordinator. Bharat's order of power,
with his answers of 13 Nov, 12:33 am:

| Role | Person | Can do | Cannot do | Change from today |
| --- | --- | --- | --- | --- |
| CEO | Shravan | Everything, as today: every lead, job and payment, permissions and roles, approvals, Settings, people with their login number and password | Nothing is closed to him | Today's Owner role, shown as CEO. Shravan has this one login only: the "Shravan (Manager)" login is removed |
| Founder | Sonveer | Sees everything that is happening, read only: every lead, job, task, payment, receipt, refund, document and attendance record. Approves attendance requests (a late arrival with a real reason, and the like) | Change permissions, give tasks, change anything else | New role, with the new right "View everything (read only)" and the attendance approval |
| Operations manager | Mukesh | Everything in the Jobs section: every job and step, reopen a step, loan jobs and their files, documents, give tasks and plan trips. All the money on jobs: see it, verify payments, receipts, reversals and refunds. Approves attendance requests | See leads; the permission section (roles, rights, people's logins); change Settings such as the steps of each stage; decide a cancel request | Today's Manager role renamed; it loses the leads and gains the money, the attendance approval and "Give tasks and plan trips" |
| Document coordinator | Akansha, or whoever holds the role | As today (every job, the customer's documents), plus give tasks and plan trips, so she can run the outside work when the Operations manager is away | As today | The new right "Give tasks and plan trips" |
| The other roles | Anjali, Aryan, Gaurav, Pankaj, Saurav | As today. An executive who wants a task moved asks the Document coordinator, the Operations manager or the CEO | As today | No change |

Two new rights, so the CEO can also tick them for another role later:

- **View everything (read only):** every lead, job, task, payment, document and attendance record, with no button that changes anything.
- **Give tasks and plan trips:** give an outside task of a job to another person, and put other people's tasks on a trip (notes 39 and 40).

Attendance requests are approved by the CEO, the Operations manager and the Founder; nobody approves
their own. The login: the username is the person's 10-digit phone number; the CEO adds a person, changes
the number, sets a temporary password and turns a login off in People, as today. Sonveer and Mukesh are
added there by the CEO once the roles exist.

To confirm with Bharat: "all of that" for the Operations manager and money is read as see, verify, reverse
a receipt and pay a refund.

### Anjali and the Jobs section (proposed, Bharat decides)

Today (Build 14) Anjali cannot open job pages; a won lead shows her one line ("Won, Job 1043,
Installation"). In today's steps no job step belongs to the Telecaller role, so she gets no job tasks.
Proposal, since she does no work on a converted customer but customers still call the number they know:

- Keep the Jobs section closed to her: no steps, no money, no documents, no tasks.
- On a won customer she sees a status card, with what a customer may know: the stage, what is happening now and who has it ("Net meter: waiting for the Torrent inspection, with Pankaj"), the next expected date, and that person's name with a call button.
- One button, "Pass a message": the customer's question or complaint goes to the person who holds the job's current step as a task ("Customer called Anjali: asks when the installer comes"), so she never has to chase it herself.

### Needs attention: what is built and what is noted

| | What |
| --- | --- |
| Built in Build 14 | The Needs attention list (phone and Windows) and its card on Home: a first call late (30 office minutes), a follow-up overdue (2 hours), a call left without its outcome (30 minutes), a visit with no executive at its deadline, a quote past its time, an open lead with no next action, calls not logged today per person. The three time limits are changed in Settings, Sales. Each row says whose it is and how late |
| Noted for the next version | A limit for quotes and one for technical checks, 1 working day each (27). The person's name and how late in place of "Our delay" (28). A late technical check under Saurav's name (26). An outside wait past its expected days under its owner's name (41). Open issues with their age (42). "Where jobs are stuck", by place (40). All built in Build 15 |
| 43, new with the roles | Needs attention gets two sides. Leads: seen by the CEO, the Founder, and Anjali for the sales team. Jobs (late steps, waits past their days, open issues): seen by the CEO, the Founder, the Operations manager and the Document coordinator. Everyone still sees their own late work in My Day at once. Built in Build 15 |

## 13 Nov 2026: two ideas taken from a competitor's advertisement (noted, not built yet)

| # | What | How it works | Status |
| --- | --- | --- | --- |
| 44 | "Today" feed for the CEO and the Founder | One live list of what just happened across the company: a new lead, a visit booked, a quote sent, a booking, a step done, an installation finished, a payment received, an issue raised. Newest first, with who did it and when, and a filter by person. Read only; tapping a line opens its lead or job. Not in the plan before | Built in Build 15 |
| 45 | Funnel on the Sales dashboard | Already in the plan (Module 7, Sales dashboard: funnel by stage and conversion; sprint 3e). Taken as: of the leads that came in, how many reached the first call, the survey, the quote and the booking, with the average days between each, by month and by person, so it shows where customers are lost. No round chart | In the plan (sprint 3e), detail added |

## 13 Nov 2026: field phones and the next build (noted, not built yet)

| # | What | How it works | Status |
| --- | --- | --- | --- |
| 46 | Location trail for the field roles (sprint 3a) | Only people marked as tracked (Pankaj, Aryan, Gaurav and whoever else the CEO marks), only from check-in to check-out. The phone records stops, not a dot every few minutes: a stop is the person staying within about 100 m for 5 minutes, saved as the place, the arrival and the leaving time. Points are taken only after about 200 m of movement, held on the phone and sent in one small batch every 15 minutes or when the network returns. A stop is named from the places Arka knows (the office, customers' sites, the Torrent and DVVNL offices, bank branches), else the area name from the phone. The CEO sees one "last seen" line per person and the day as a list of stops with times, not a live map. The stops are deleted after 7 days by a nightly job (Bharat, 13 Nov; the plan said 90 days); the check-in and check-out on the attendance record stay as today. A checked-in phone that sends nothing for 20 minutes is flagged | Built in Build 15 |
| 47 | Offline for field work (sprint 3a) | Marked important by Bharat. With no network (a roof, a basement, a bank), the phone still opens the day's tasks and jobs, takes the step photos and numbers, and saves a Done; everything waits on the phone and goes up by itself when the network returns, with a small "waiting to send" mark until it does | Built in Build 15 |
| 48 | One-tap updates | When a newer build is out, Arka says "New build, tap to update" on opening and installs it, on Android and on Windows, so nobody reinstalls by hand from GitHub | Built in Build 15 |
| 49 | Start a running job at its current stage | For the customers already in progress on switch-over day: a job is entered at the stage it has reached, the earlier steps marked "done before Arka" in one go, with the payments already received entered as receipts | Built in Build 15 |

### The next build, as Bharat wants it (13 Nov)

One build, not three: everything noted here that is still to build (notes 23 to 33, 36, 39 to 44 and 46 to
49, the Torrent and DVVNL steps, the roles, Anjali's status card once decided) together with the rest of sprint 3a
(the customers list and page, the location trail, the offline copy, the Drive upload test).

Waiting on Bharat before the parts that need them can be built: the loan job process; the Firebase
project for push notifications (33); the open points on the Torrent survey timing and on the DVVNL estimate, switch-on, meter and last 15%.
Later, not in this build: the locked price list and the quote at the site (35), leads from the website
and Meta forms (34), the installation calendar (38), the funnel and the other dashboards (sprint 3e).

## 13 Nov 2026: the bank loan job (noted, not built yet)

Bharat's description of 13 Nov (2:34 pm and 2:53 pm). He says there is more to the bank process than he
knows today; this is what is known so far. Today Arka's loan track has six steps (pre-check, JanSamarth,
branch visit, sanction, WCR and bank visit, bank payments); the pre-check stays.

| # | Step, in order | Who | As Bharat described it |
| --- | --- | --- | --- |
| 1 | Loan pre-check (CIBIL, running loans, co-borrower) | As today | Kept |
| 2 | Agreement made | Akansha | The same step as on every job (registration) |
| 3 | Feasibility report made on the PM Surya Ghar portal | Akansha | Right after the agreement, in the same sitting when the pre-photo and the rest are in hand. The approval of feasibility comes by itself after the report, so the loan file does not wait for it |
| 4 | Loan application made on the JanSamarth portal | Akansha | Right after the feasibility report. Once it is uploaded, the digital approval letter comes back |
| 5 | Bank file made and printed | Akansha | The 12 documents below: she makes some and gets the others from the bank and the PM Surya Ghar portal |
| 6 | Bank file submitted at the bank | The executive who won the lead, by default | Someone else can be given it (note 39) |
| 7 | Loan status checked at the bank | The same person, by going to the branch | A wait of 7, 10, 15 or up to 30 days, depending on the branch and its manager. The visits are to stay in touch and find what is holding it. Each visit ends with one tap: Pending, Bank asked for something (opens an issue, note 42), Approved, or Rejected; then the next check date in one tap (in 3 days, in a week, or a date) |
| 8 | Approved: the bank pays | The bank | The money comes by itself after the approval, without being asked for. In Arka it is recorded as Loan disbursement 1 when it arrives |
| 8a | Rejected | Akansha, then the executive | The application is made again and applied again (steps 4 to 7 repeat) |
| 9 | After installation: WCR file made and submitted at the bank | As today (the WCR is signed at installation; the bank visit is the bank work owner's) | The bank then pays the last 30% (Loan disbursement 2) |

The bank file (12 documents):

| # | Document | Where it comes from, as Bharat said |
| --- | --- | --- |
| 1 | Digital approval letter | Comes back from JanSamarth after the loan application is uploaded |
| 2 | Quotation | |
| 3 | Aadhaar | |
| 4 | PAN | |
| 5 | Electricity bill | |
| 6 | Empanelment letter | |
| 7 | E-token | The PM Surya Ghar portal |
| 8 | Acknowledgement letter | |
| 9 | Feasibility report | Made on the PM Surya Ghar portal (step 3) |
| 10 | Pre-photo | The photo of the site before installation |
| 11 | Approval of feasibility | Comes by itself on the PM Surya Ghar portal after the report, and is downloaded from there |
| 12 | Receipt | The receipt of the customer's own share: the bank lends at most 90% of the quotation, and the file shows what the customer paid outside the loan (margin money) |

Most of these come from the PM Surya Ghar portal; Akansha makes some and gets some from the bank. As with
the DVVNL file, Arka shows the checklist with each document ticked present before printing.

On document 12: Arka's receipts come from the receipts ledger, so a receipt exists only for money
recorded as received (the booking amount already paid counts as the customer's own share, and a margin
money receipt is made when that money comes in). A receipt for money not received, or a quotation raised
for the bank, is not something Arka will produce; Claude raised this with Bharat on 13 Nov.

### Still open (loan)

1. Does the JanSamarth application need the customer's one-time code?
2. What the handover waits for on a loan job, and when the customer pays his own share.
3. The rest of the bank process, when Bharat has it.


## 13 Nov 2026, night: Build 15 is split in three parts

Build 15 (everything in these notes plus the rest of sprint 3a and the lead intake) was started on
13 Nov as a base and seven pieces. All seven were cut off by the usage limit. Every piece is saved on
GitHub. The full state, piece by piece, is in the project doc `claude/build-15-status.md` (the same file
is `docs/build-15-status.md` in the repository).

The rest is split in three parts, done one after the other, with one release at the end of Part 3:

1. **Part 1: Leads, roles, Settings and Customers.** The database for roles, View everything, customers,
   places and the location trail is done and checked (693 tests pass). Left: the Leads database part
   (written, not running yet), its tests, the lead intake and 12-month erasure functions, the Drive test,
   and a last check of the Leads and Settings screens (both already pass the analyzer and tests).
2. **Part 2: Jobs.** The Torrent, DVVNL and loan steps, waits and checks, issues, Give to, trips, the job
   team, the running job. The database part is about two thirds written; the screens pass the analyzer.
3. **Part 3: Field phones, Home, then the release.** The location trail, one-tap updates, offline, the
   Today feed and tabs by rights (written, not compiling yet), then the merge, the Android and Windows
   builds, and Build 15 on the phones with its test list.

## Build 15: what to test

Before starting:

1. Once, first: the Android signing key, `docs/ACCOUNTS.md` section 6. Build 15 was made before the key
   existed, so then, in GitHub, Actions, App, Run workflow: it makes the same build signed with the key
   (numbered one higher). Install that one; every build after it installs over it with one tap. Skipping
   this works too, but the first update after the key is set asks to uninstall Arka once more.
2. Install it from "Latest test build" on the phones (uninstall Build 14 first: it was signed with another
   key) and on the PC. Build 14 has no updater, so this one is by hand; from then on Arka offers each new
   build itself.
3. In GitHub, Actions, run "Load demo data (test database only)": the Build 15 story is in it (Rajendra's
   loan file at SBI Kamla Nagar, Brijesh's agreement stamp on Pankaj's trip, Saurav leading Kamlesh's
   installation).
4. As Shravan (CEO), in More, People: add Sonveer with the Founder role and Mukesh with the Operations
   manager role, each with a login; mark Pankaj, Aryan and Gaurav as tracked.
5. On the phones, allow location when Arka asks at check-in ("Allow all the time" if offered).

| # | Log in as | Check | Notes |
| --- | --- | --- | --- |
| 1 | Shravan | The owner role reads CEO; the "Shravan (Manager)" login is gone | Roles |
| 2 | Mukesh | No Leads tab; every job, its money, Give to and trips work | Roles |
| 3 | Sonveer | Every tab opens; no button changes anything (no Save, Done, Collect) | Roles, View everything |
| 4 | Anjali | Add a lead: it says "Lead added"; the lead line reads "Website enquiry, given to Anjali" for a website lead | 23 |
| 5 | Aryan (phone) | After a Connected call on a new lead, one quick pick of what the customer said before anything else | 24 |
| 6 | Aryan | The lead page header and the next action card: whose it is and how late, with Change | 25, 28 |
| 7 | Aryan, Saurav | A quote sent while Saurav's technical check is open is marked so; the stage says the check is still open | 26 |
| 8 | Shravan | Needs attention: a quote or technical check late by one working day shows with the person's name and how late | 27, 28 |
| 9 | Aryan | Quotes: every quote opens; numbers read Q-0005, Q-0005 B, Q-0005 B R2 with what changed; Revise the quote from the quote task | 30, 31, 32 |
| 10 | Aryan | A lead's documents taken before booking join the job's checklist at Won | 36 |
| 11 | Akansha | Brijesh Kumar Singh (Torrent): Registration in the new order; Load enhancement only after the portal registration; the agreement waits for it | Torrent steps |
| 12 | Pankaj (phone) | Outside work: the Torrent office group with Brijesh's stamp on the trip planned for the next working day, one carry list; "take along" when one task there is due | 40 |
| 13 | Akansha | Give to: a bank or DISCOM task to Gaurav with a one-tap reason ("already going there"); both are told | 39 |
| 14 | Aryan | Rajendra Prasad Bhatt (loan): "Loan approved by the bank" waits on "SBI, Kamla Nagar (Mr. Bhardwaj, ...)"; Check now: Still waiting with a new day, Bank asked for something, Approved, Rejected | 41, loan |
| 15 | Aryan | Rajendra's small issue (co-applicant) shows on the job and on My Day; Resolve it with a note | 42 |
| 16 | Akansha, then Pankaj | A DVVNL job at Net meter: the DVVNL file asks the customer's subdivision and ticks its 10 documents ("In Arka" marks the ones the job has); Pankaj's sign at "DVVNL (subdivision) subdivision", then the submission at "DVVNL division office, Kamla Nagar"; no estimate, no survey | DVVNL, 14 Nov |
| 17 | Pankaj, Akansha | A Torrent job at Net meter: the Torrent survey check 7 days after the upload, the estimate, the meter, then Solar ON: switched on, JCR made (Akansha), JCR submitted, the last 15%, the handover | Torrent steps |
| 18 | Anjali | A won lead shows the status card (what is happening now, whose, by when); a message passed from it reaches the person on the current step as a task | Anjali's status card |
| 19 | Shravan, Sonveer | Home: the Today feed, live, filtered by person | 44 |
| 20 | Shravan, Mukesh, Akansha | Home and Needs attention: the Jobs side (late steps, waits past their days, open issues); Anjali sees only the leads side | 43 |
| 21 | Shravan | Job page, Team: each stage's person ahead of time; pick or change the installation lead (Kamlesh Yadav's job: Saurav) | 29 |
| 22 | Shravan | Jobs, Add a running job at Installation with two receipts: the earlier steps say "Done before Arka" and the money is verified | 49 |
| 23 | Pankaj (phone), then Shravan | Check in and move about: Shravan's Last seen shows Pankaj's place; his day lists stops (5 minutes in one place makes a stop) | 46 |
| 24 | Saurav (phone) | Airplane mode: My Day opens from the phone's copy ("Saved on this phone, ..."); finish a step with its photos; "1 waiting to send"; network back, it goes by itself | 47 |
| 25 | Anyone | When Build 16 is out: "New build, tap to update" at the top; Update installs it (Android asks once; Windows restarts into it) | 48 |
| 26 | Shravan, Akansha | Customers: the list and a customer's page with their leads and jobs | Sprint 3a |
| 27 | Shravan | Settings: office hours and holidays; a wait's first check that would fall on a holiday moves to the next working day | Platform |
| 28 | Shravan | The Drive test, after the Drive connection (`docs/ACCOUNTS.md` section 7) | Sprint 3a |

## 24 Nov 2026: leads, visits, quotes and the technical survey (solution approved 24 Nov, not built yet)

Request R25. Bharat asked for the solution first, with no code; it is `docs/leads-visits-quotes.md`, and he
approved and locked it the same day (R26). Then
the leads are built (Step 1, Build 16), then the quotes and the technical survey (Step 2, Build 17).

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 50 | The Leads boards of 24 Nov | Everything is fine except how the stages are shown | The boards are approved except the stage card and the ring; note 52 replaces those | Approved; the two pieces are redrawn at the start of Step 1 |
| 51 | Lead score | The hot and cold rating, and the framework behind it, needs work | One lead rating, Hot, Warm or Cold, from fit, timing and contact, with its reasons shown; it moves by itself and sets the order and the follow-up days (solution, section 2) | Approved 24 Nov; Step 1 |
| 52 | Lead page, stages | From the stage he cannot tell whether the visit is done: sometimes the quote goes before the visit and sometimes after | Progress in place of the stage line: Contact, Site visit, Quote and Booking (and Technical survey when one is asked), each with its own state, date and person; a ring of 4 parts (section 3) | Approved 24 Nov; Step 1 |
| 53 | Before a visit | Should the executive call an hour, half an hour or 5 minutes before leaving? | A confirmation call 60 minutes before the visit (Settings), with "Leave by" worked out from the distance when the site's pin is known; one tap for how the call went (section 4) | Approved 24 Nov; Step 1 |
| 54 | Going to a lead | A button to say "I am on this lead now" | Start the trip and I have reached, with time and place; the team sees who is on the way to whom; one trip at a time (section 4) | Approved 24 Nov; Step 1 |
| 55 | At the door and after | The lead may not answer, may ask for another time, may keep him waiting, or may call back later | No answer, Another time (who moved it), Customer not here with a wait clock, Running late, Cannot go; a call back from the customer offers to book the visit again (section 4) | Approved 24 Nov; Step 1 |
| 56 | Start of the meeting | The meeting starts only after a code sent to the lead on WhatsApp is typed in by the executive | The customer's code with the place makes the visit Verified; without a code the meeting starts with a reason and a photo, marked Not verified (section 5) | Approved 24 Nov; Step 1; needs the WhatsApp updates number and Meta's verification |
| 57 | In the meeting | Take the requirement, or build the quote there; the app works out the price with margin; what the app cannot price becomes a request | The meeting screen and its results; the quote now (from the price list), later (the executive's task) or by the office (a quote request) (sections 6 and 7) | Approved 24 Nov: the meeting in Step 1, the price list and the quote at the site in Step 2 |
| 58 | Quotes sent to the office | He (as Shravan, the CEO) sees the quote tasks that executives send; they come to him and he can give each to anyone | The Quote desk: every quote request lands with Shravan, who makes it or gives it to anyone who makes quotes; due times and Needs attention (section 7) | Approved 24 Nov; Step 2 |
| 59 | Technical survey | Include it: the executive asks the technician for a technical visit of a site and it shows in his tasks; surveys only, no installation tasks | The technical survey, grown from the technical check: the request, the technician's tasks, the visit steps, a guided form, four results (section 8) | Approved 24 Nov; Step 2 |
| 60 | Scope | Leave Jobs where they are. This sprint is leads, quotes, inventory and attendance, everything but Jobs. First the solution, then the leads, then the quote and the technical survey | Jobs are on hold; the plan is Step 1 (Leads, Build 16) and Step 2 (quotes and the technical survey, Build 17), then inventory and attendance (`docs/PLAN.md`, sections 3 and 4) | Done in the docs |

## 24 Nov 2026, 4:12 pm: the first call form, lost reasons, pictures (approved 24 Nov, not built yet)

Request R27, answered in `docs/leads-visits-quotes.md`, sections 12 to 14.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 61 | Before a visit | Does the solution let the executive call before leaving and, when the customer does not pick up, choose quickly what happened: not picked, rescheduled, anything like that? | Yes, as locked in section 4: the confirmation call with one tap after it (Confirmed, leaving now; Asked for another time; No answer), a second try after 10 minutes, then Go anyway or Not reachable; at the door Customer not here with a wait clock; Running late; Cannot go | Answered; approved 24 Nov; Step 1 |
| 62 | The look | Without clutter, add emojis or art only where it is needed and makes sense, easy and good on the eyes | Work screens stay quiet; a small drawing in one style at empty lists and at moments (Won, Verified, the loan result, the wait); emojis only in the WhatsApp messages to customers, because they look different on Android and Windows (section 14) | Approved 24 Nov (R28); Step 1 |
| 63 | The first call | Anjali has a phone and a tablet: on the tablet she fills, for the first call only, a simple form for a lead made by hand or from the website or Meta form: the average bill, the size wanted, on-grid, hybrid or off-grid, single or three phase (three phase from 5 kW), the structure only if they mention it (hot-dip, ZAM, pre-GI), own funds or loan; for a loan whether the registry and the bill are in one person's name, the age (a loan is easy under 55), and with no registry whether they file ITR (with neither it will not work); and space for notes | The first call form: four blocks answered by taps, filled from the form the lead came with, saved as she types; the loan pre-check with its result in words; the call from the tablet to her own phone (section 12) | Approved 24 Nov (R28); Step 1 |
| 64 | Lost | A lead is lost with a reason, picked or typed, in categories: a better price, a competitor, the plan delayed, not interested, papers missing for a loan; proper terms | Closing with a reason: groups Price, Competitor, Timing, Interest, Finance, Eligibility, Site, Contact, Our side, Other; the reason files the lead as Lost, Nurture or Disqualified and asks the facts it needs; the list in Settings (section 13) | Approved 24 Nov (R28); Step 1 |
| 65 | The lock | ITR is asked only when they have no registry. The call before leaving is good. Yes to all. Design the artwork first, update the docs with everything locked, and save the designs so another thread can read them. No code yet | Sections 11 to 14 of the solution are approved; the ITR line says so. The drawings are designed: `design/new-look/art/` and the canvas. The approved sketches are written down in `design/new-look/README.md` for the boards of Step 1, Part A | Done in the docs; the code waits for his word |
| 66 | At the site | Add a step where the executive photographs the site and the roof. Most customers allow it, some only want the price. How to stop executives using that as an excuse, and what if they forget? | Site photos as a step of the meeting: a small must set, Arka's camera only with time and place, the meeting cannot end without the photos or a reason, the telecaller asks the customer on the next call, the lead and the quote show "roof not seen", no booking without a roof seen, and the CEO sees each executive's count (solution, section 15) | Proposed 24 Nov (R29); waiting for his yes |
| 67 | Roof photos | Yes to the idea, but the photos are low priority when the customer is not interested: a must only when the customer is almost won or won. A task for every forgotten photo would clutter the phone. Build another solution for this part only; the rest is good | Section 15 rewritten: the photos are offered in every meeting and skipped with one tap and a reason, with no task; one task appears only when the lead is almost won (Hot with a quote sent, or Ready to book) and rides on a planned visit; a must at Won; the task removes itself when the lead cools or closes | Proposed 24 Nov (R30), replaces the solution of note 66; waiting for his yes |
| 68 | The meeting | Keep it simple: make the requirement and the photos mandatory. Only when the lead does not allow photos can the executive choose from options. Then a requirement for the quote, or the quote right there, as before. Note it, do not code, lock it in Step 1 | Section 15, final: End the meeting stays closed until the requirement is saved and the photos are taken (house front, roof from two corners, meter with the main board) with Arka's camera; the one way out is "The customer did not allow photos" with a reason; the visit and its quote then say so. A meeting that ends as Lost or Disqualified needs only its reason | Approved and locked 24 Nov (R31); Step 1. Replaces the solutions of notes 66 and 67 |

## 25 Nov 2026: the artwork in the logo's 3D finish, and the app icon (designed, not built)

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 69 | Artwork, icons, the app icon | Work again on the artwork, the icons and the emojis: make them 3D and glossy like the ST Green logo (sheet 11A), where that looks good. Make that logo's roof the official app icon. Design everything the app needs, on the design page | The app icon redrawn as a vector from the logo sheet, with its Android and Windows sizes and the notification mark. A set of 25 small 3D pictures in the same finish, with the places they are used. Files in `design/new-look/art3d/`, sheets on the canvas, rules in `design/new-look/README.md` and the solution's section 14 | The app icon: decided. The 3D set: proposed 25 Nov (R32), waiting for his yes |
| 70 | The 3D pictures | Are all the icons covered, whatever the app needs so far? And show some screens with these icons used | Answer: the 82 line icons the app uses stay; the 25 pictures cover every planned picture place in leads, visits, quotes and the technical survey; six states, attendance, inventory and Jobs are not drawn yet. Five screens drawn with the pictures in use, including the lead page with the locked Progress card (`design/new-look/README.md`, the canvas) | Shown 25 Nov (R33); the 3D set still waits for his yes |
| 71 | Icons everywhere | Yes, now the app looks lively. Make the remaining icons too: WhatsApp, Log, Visit and Quote are not updated. Update everything, artwork and icons, with the new theme | The set grows to 51 pictures (the tabs, search, filters, add, a person, settings, log out, no network, an error, Lost, an update, check-in, inventory and more). Every Leads board is redrawn with them; arrows, a tick in text and the glyph on a filled button stay plain lines. Files in `design/new-look/art3d/` and `design/new-look/leads/`, rules in `design/new-look/README.md` | Approved 25 Nov (R34); designed, not built |

## 25 Nov 2026, 12:14 pm: the update popup, the WhatsApp icon, the site's location (not built yet)

Request R35. The answers are in `docs/leads-visits-quotes.md`, sections 14, 16 and 17.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 72 | Updates | When a new version is pushed on GitHub, give them a popup to update when they open the app, 3 times in a day, and show the update in the Updates tab. Is this there already? If not, note it | Partly there (note 48): Arka looks for a newer build on opening and after 6 hours away, shows a strip at the top, and More has the Updates page with Update now. New: a popup on opening while a newer build is out, at most 3 times a day and not twice within 2 hours, with what is new, Update now and Later; never over a running visit or an open form; the Updates page gains "What is new" (section 17) | Approved 25 Nov (R36); Step 1, Part G |
| 73 | The WhatsApp icon | Update the WhatsApp icon like the real WhatsApp, because this one looks like text | WhatsApp buttons and WhatsApp lines carry WhatsApp's own icon: the official file from Meta's brand page, unchanged, not redrawn and not given the 3D finish. It is the one icon outside the 3D set. It is not drawn by us, because Meta allows only its own file and no look-alikes (section 14) | Decided 25 Nov (R35); waits for the icon file from Bharat; Step 1, Part B |
| 74 | Details, the address | The customer's details have the address: add the location too. Customers mostly send the location on WhatsApp, so Anjali can copy and paste it, and the executive opens it from there straight in the maps app on his phone. A solution, no code yet | The lead already has a pin and Directions, but the pin can only be set by standing at the house. New: a Location line under the Address with Paste location (WhatsApp locations, Google Maps links short and long, plus codes, coordinates), Share to Arka on Android, a check before saving (distance from the office, a warning beyond 60 km), Open in Maps with the route, Ask on WhatsApp; a pasted pin is made sure, or moved, at the first meeting (section 16, four defaults) | Approved and locked 25 Nov (R36); Step 1, Part F |

## 26 Nov 2026, 10:34 am: the quote is the PDF, made and sent from Arka (proposed, not built)

Requests R42 and R43. The answer is in `docs/leads-visits-quotes.md`, section 18.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 75 | The requirement and the quote | A quote means the quote PDF, sent to the customer straight from the app, as the standalone quote app did; it comes into Arka as a module. An easy requirement form for the executive, who then makes the quote himself or sends it to the office. I read the requirement and make the quote, or give the task to anyone, the one who made the quote task included. Making the quote from the requirement fills the quote form. Or a better, easy and flexible solution. No code yet | One quote sheet in three parts that changes hands: the requirement (an easy form for the phone: nothing asked twice, the size suggested, a kit in one tap, Office decides on every product pick, options, two levels of ready), price and terms (Quote Maker's form; the price typed now, from kit prices next, from the price list later), the PDF (both Quote Maker designs, a preview, Send on WhatsApp). The fork after Save: I make it now, I make it later, The office makes it. The Quote desk reads the whole requirement on one page, makes the quote from it or gives it to anyone with a note. Four build pieces, Q1 to Q4; five decisions with defaults (section 18) | Proposed 26 Nov (R43); waits for his yes, then boards, then code. Needs the Quote Maker v2.11 source again |

## 26 Nov 2026, 11:27 am: the look of the quote PDF (drawn, waits for his word)

Request R44. The design is in `design/new-look/quote/` and on the canvas page "Quote PDF".

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 76 | The quote PDF | First design the PDF: how it will look, smart and good looking | Five A4 pages in ST Green's brand, drawn for a phone first and printable for a bank file: the offer (the price sum: you pay, less the subsidy to your bank, is your net cost), the system, the savings (the bill before and after, units by month, payback), price and payment (the three payments, how the subsidy reaches the customer), next steps and terms (who does each step, the papers to keep ready, signatures). Call and WhatsApp work inside the PDF. Every figure comes from one set of sums; the names and figures are samples | Shown 26 Nov; waits for his word |

## 26 Nov 2026, 12:06 pm: the part pictures, a table, the short quote, a name for the look (drawn, waits for his word)

Request R45. The design is in `design/new-look/quote/` and on the canvas pages "Quote PDF", "Quote PDF, short"
and "Quote PDF: options and the style".

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 77 | The quote PDF | The pictures for the panels, the inverter, the structure and the wiring were not made for them. He likes page 2 as cards; also a table version, smart and easy. A version of the whole PDF in 2 pages (3 if better): what they get, the money and the kW; then the process and what is different about us in Agra and Mathura: quality in every part, each part thought out by Shravan, an engineer, ZAM and the best from panels to wires and earthing, where others compete on price with poor material. Say it smartly, with icons or a diagram, do not copy his words, do not clutter. A name for the style of the app and the PDF | Six new pictures in the 3D finish (panel, structure, cable, inverter, protection box, earthing). Page 2 as cards with them, and as a table of the six parts with why each matters. A short quote of 3 pages: the offer; "Every part matters, not only the panels" (the six parts in the order the power travels, what we fit and why, chosen by Shravan, and "ask each vendor the same six things", with no vendor named); the six steps with what is paid at each. The look is named Sunlit, with five rules | Shown 26 Nov; waits for his word |

## 26 Nov 2026, 12:40 pm: what ST Green fits, and the short quote for on-grid and hybrid (drawn, waits for his word)

Request R46. The design is in `design/new-look/quote/` and on the canvas pages "Quote PDF", "Quote PDF, short:
on-grid", "Quote PDF, short: hybrid" and "Quote PDF: options and the style". His rules for the parts are also in
the solution, section 18, Part 3.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 78 | The quote PDF | Keep "You book. We do the rest." in the short PDF as it is in the big one. Remove "What you get" from page 1 of the short PDF, and the description under "Every part matters, not only the panels". The structure depends on what the customer chooses: ZAM (width 160 mm), HDG (width 150 mm) or Pre-GI (normally less). AC and DC cables are Havells or Polycab only, pure copper, not copper coated: 4 sq mm for single phase up to 5 kW, 6 sq mm from 5 kW on three phase, 10 sq mm for 10 kW and up. The inverter is Deye by default, in on-grid too. In the description of each part do not tell what it does: tell why this brand or material, and how it is better (as ZAM is), short and crisp. A hybrid may use a battery: make both on-grid and hybrid. The long PDF stays, with its headings and descriptions changed the same way, and without the units graph | The short quote in two kinds, three pages each: on-grid and hybrid with a battery. Page 1 without "What you get". Page 2: the parts in the order the power travels, each with why this make or material (panels, structure with its width and legs, cable by size, Deye inverter, the battery in a hybrid, protection boxes, earthing). Page 3: the six steps drawn as in the full quote, the three payments under them, the four papers, Ready to book. The full quote: the same words on pages 1 and 2 (cards and table); page 3 without the units graph, with three figures in its place (the roof makes, the home uses, the bill falls by). The quote picks the cable size from the phase and the kW, and the structure words from the customer's choice. A seventh part picture, the battery | Shown 26 Nov; waits for his word. Open: what the two widths are measured on, the figure for Pre-GI, his reason for Deye in a line |

## 26 Nov 2026, 1:15 pm: the short quote's parts as a plain table (drawn, waits for his word)

Request R47. The design is in `design/new-look/quote/` and on the canvas pages "Quote PDF, short: on-grid" and
"Quote PDF, short: hybrid".

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 79 | The short quote, page 2 | Remove the description from the short one and keep it in table format. The warranty and the like we fill in the quote form, and the PDF goes by that. He does not like the page as it is: go with an easy table, simple yet smart. Everything else seems fine | One plain table: a picture, the part, what we fit (the make and size, its specification under it) and the warranty. No description of a part. Six rows on-grid, seven with the battery, in the order the power travels. The warranty of each part is a field of the quote form, and the PDF prints what the form holds; a part with none filled shows none. The full quote keeps the reasons on its page 2 | Shown 26 Nov; waits for his word |

## 26 Nov 2026, 1:31 pm: the last design changes to the quote PDF, and what the quote settings hold (drawn, waits for his word)

Request R48. The design is in `design/new-look/quote/` and on the canvas pages "Quote PDF, short: on-grid",
"Quote PDF, short: hybrid" and "Quote PDF". The rule for the settings is in the solution, section 18, "What can
be changed, and where".

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 80 | The quote PDF and the quote settings | One last change in the design. The sales executive's icon should look like a sales executive. From the quote module I can change headlines such as "Every part matters, not only the panels". Remove the warranty from the table: every item differs and it complicates it; mainly we look at the panels, the inverter and the structure; pull it out or show it in another smart way. These values (the warranty, 4 sq mm, the width of the structure and the rest) can be changed from the quote settings, right? Earthing can be copper bonded or GI, 2 metres or 3 metres: make it changeable from the quote settings and the form; for now 3 earthing pits, 2 metres, copper bonded. Remove my name from "Chosen part by part by Shravan" and say something smart. Add ACDB and DCDB to the table: Havells and Waaree only, not cheap ones | A sales executive picture in the 3D finish. The short quote's table: the part, what we fit, its size and details, with ACDB and DCDB (Havells or Waaree) and earthing (copper bonded, 3 pits, 2 m rods) as rows and no warranty column. A warranty band under it with big years for the panels, the inverter and the structure (and a battery in a hybrid). The line without a name: "A system is only as strong as its weakest part". Yes to the settings: every headline, make, size, earthing choice and warranty year has a default in Settings, Quote Maker, and the quote form can change it for one quote | Shown 26 Nov; waits for his word. Open: the warranty years of the structure and of a battery; "GI boghi" read as a GI pipe rod |

## 26 Nov 2026, 1:57 pm: the short quote's table written his way, and a calmer last page (drawn, waits for his word)

Request R49. The design is in `design/new-look/quote/` and on the canvas pages "Quote PDF, short: on-grid" and
"Quote PDF, short: hybrid". The full quote is unchanged.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 81 | The short quote, pages 2 and 3 | With a screenshot of one row ("6 × Waaree 540 W" in bold, "TOPCon cells, DCR" under it): I liked it written in this way. On the last page of the short PDF I want the cards of "You book. We do the rest." and after them "How you pay us" too, but the third page feels cluttered: any solution for that? | Page 2: two columns, the part and what we fit, and every part written as a bold line with its detail under it (the panels "6 × Waaree 540 W" over "TOPCon cells, DCR"; ACDB and DCDB "Havells or Waaree" over "Breakers and surge guards"; earthing "3 copper bonded pits" over "2 m rods, with a lightning arrester"). Page 3: four things in place of six. The six step cards. "How you pay us" as one band of three cells under the three columns of cards (35% at booking, 50% before dispatch, 15% after installation, each with its amount; the total beside the heading; no numbered discs, no notes). One closing bar, "Ready to book?" with Call and WhatsApp, with the four papers to keep ready as a strip inside it. The terms and the ways to pay as one paragraph of small print. Checked: every page has room, no word is cut, and the changed pages draw the same in Chrome's engine and in Poppler | Shown 26 Nov; waits for his word |

## 26 Nov 2026, 3:21 pm: the quote module: the product list, the PDF and WhatsApp (proposed, not built)

Request R50. The plan is in `docs/leads-visits-quotes.md`, section 19.

| # | Where | What Bharat said | Solution | Status |
| --- | --- | --- | --- | --- |
| 82 | The quote module | Whenever a quotation is built it makes a PDF like the new design, and sending it on WhatsApp sends the PDF and the text by itself: the text Quote Maker had, with the names and the rest filled in. In the quote settings I can choose the long or the short quotation; by default it makes the short one. Look at the quotation app first (choosing from dropdowns, the brands and the models of each brand, adding new brands), then integrate it. Note the features, look, then lay out in text what to build; no code. Tell me more about the dropdowns and the product list in place of typing: what we have built and what better we can do | One product list in Settings, Quote Maker: categories (panels, inverters, batteries, structure, cables, ACDB and DCDB, earthing, extras), brands with their models and specs, add, retire, the default; filled once from Quote Maker's export; later the inventory's item list. At the quote: the brand, then the models of that brand; only what fits; counts and sizes worked out; kits first; Not in our list with Add to our list; a copy of each part kept on the quote. Every quote makes its PDF in the Sunlit design, short by default and switchable on one quote, drawn by Arka with no network needed. The WhatsApp message with blanks, in three texts. Sending in two stages: with the build the chat opens with the PDF and the message attached and he taps Send; with the WhatsApp API it goes by itself from ST Green's number | Proposed 26 Nov; waits for his yes and for the Quote Maker source, its settings export and screenshots of its product settings |

## 26 Nov 2026, 4:12 pm: making a quote, the quote file and the quote number (drafted, waits for his word)

Request R52. The draft is in `docs/leads-visits-quotes.md`, section 20. The screens are in
`design/new-look/quotemaker/` and on the canvas page "Quote maker: draft".

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 83 | Making a quote | Boghi is not an earthing brand: it is a process of doing the earthing; GI is the rod type that goes in it, and the other type of rod is copper bonded. I am Shravan Chaudhary. Do you have a smart solution for the quote-making process and its settings, as flexible as our Quote Maker and even better in its screens and the whole process? First give me a draft of how it will work and the screens on the phone and the PC; do not code it yet. I will feed the products day by day, and give a starting list. The office phones use WhatsApp Business. The quote number or naming format should be good where one customer has several requirements. Later I will add the prices day by day, so the executive only chooses the products and they get their price (not planned now) | Set right: earthing is done by the Boghi process with a GI or copper bonded rod (solution, sections 18 and 19, and the design's data). The licence question is closed and the Quote Maker source is kept in `reference/quote-maker/`. Sending opens WhatsApp Business. The draft: a quote is built on the PDF's own table, one screen for the requirement and the quote; a kit first, then only the changes; every part can be picked, typed or left to the office; Arka works out the counts, the sizes and the subsidy and says so; the customer's quote file holds his options (A, B, C) and their revisions; the number is STG/Q/26-27/0124, then -B for a second requirement and Rev 2 for a changed quote; products are fed through four doors (paste a list, add in Settings, add from a quote, the list of typed parts) and need no price; on the PC the PDF is live beside the builder. Nine boards for the phone and the PC | Shown 26 Nov; waits for his word, the starting list of products and Quote Maker's last quote number of this year |

## 26 Nov 2026, 5:02 pm: one quote screen at a visit or not, who makes it and by when (drafted, waits for his word)

Request R53. The solution is in `docs/leads-visits-quotes.md`, section 20, "At a visit or not". The screens are
on the canvas page "Quote maker: draft", in its top row.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 84 | Making a quote | The office does not decide the inverter. At a visit or not, the executive makes the quote for the lead from its lead page: does he take the requirement in that form or quote directly, are they different forms; at a visit should he take the requirement or fill the quote form with it? He can keep the quote work for himself with a due time; sent to the office it is due in 24 hours by default, with urgent choices such as 2 hours or 6 hours. Tell the solution, then the build starts; do not build yet. No off-grid for now: only on-grid and hybrid; switch off-grid off and say it is being built | One form: the requirement is the top half of the quote (the customer card with how he pays, size and type, a kit, the parts, More details); price and terms is the bottom half. The same screen opens from the lead page at a visit or not. At a visit the top half and the photos are a must before End the meeting; the quote can be sent there, or End the meeting asks who makes it. Not at a visit he fills both halves and sends, or Finish later asks who finishes it. Who makes the quote: make it now; I finish it later, due today 7 pm by default (tomorrow 12 pm after 5 pm), tomorrow 12 pm, or a time he picks; the office makes it, due in 24 hours by default (the same time the next working day), urgent 6 or 2 office hours with a push, with a note, and back to him to send or sent by the office. Each choice shows the time it gives; the figures are in Settings, Sales. No part is left to the office: the inverter follows the size, the type and the phase, Deye by default, and says Auto. Off-grid is greyed with "Being built" on the phone and the PC. Build 16's requirement form becomes the top half; the desk's due rule, the Urgent switch and the 7 pm task change as written | Shown 26 Nov; waits for his word, then the build: the product list and the picker, then the quote screen with who makes it, then the PDF and sending |

## 28 Nov 2026, 3:51 pm and 4:39 pm: follow-ups that cannot be gamed, and the gaps in the workflow (proposed, waits for his word)

Requests R58 and R59. The solution is in `docs/leads-visits-quotes.md`, sections 21 and 22 (the project doc
`claude/arka-follow-ups-and-gaps.md` holds the same).

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 85 | Follow-ups | Is our workflow of putting in a follow-up right? Won't lazy employees exploit it? What should a follow-up hold: what action we took or what conversation we had, what happened, and what I will do next? We basically have two tasks, the quote and the technical survey: do we have more, or will we need more? We give tasks, but a follow-up can be put for free. Design a smart system with proper terms and features, not my words copied; can the current app handle it, for everyone including Anjali? Do not code; give the solution | The shape is right and the date is the leak. Five rules on the date: a follow-up keeps the day it was due and late counts from it; four ways to move (the customer asked, only after a conversation, up to 30 days; my day is full, once, to the next working day; waiting on our side, no date; not reachable is a try, not a move); a try counts only when Arka sees it; our silence never cools a lead; only the customer says Not now and only Arka says Not reachable. The escalation ladder with a rescue call by Anjali, weekly spot checks and a Monday scorecard. The follow-up record: the outcome (how, result, where the customer stands in eight picks that set the next action, the main worry, what we did or promised, one line) and the next action. Tasks in two families, conversations and work, with one new kind, Collect the booking; no free tasks | Proposed 28 Nov; waits for his word |
| 86 | The workflow | Is anything else needed in this workflow, observing it as a user of Arka? Take the likely situations of using the app from our side, see what flaws there are and the important things to add; for now note what you told me | Eleven situations walked against the code, each with a fix: Share to Arka for WhatsApp chats, device health for the call log, a Quote desk backup, a price floor per kW, a commercial segment, an overflow line with Give many, a duplicate hint by address, a playbook for each follow-up step; later nearby installs, a win-back call, lead outcomes sent back to Meta. Collect the booking takes the papers. One decision to revisit: leads an executive brings himself | Proposed 28 Nov; waits for his word |

## 28 Nov 2026, 5:16 pm: no subsidy is not commercial, who passes a follow-up on, the logo and the Jobs picture

Request R60. Row 5 of section 22 and rule 2 of section 21 in `docs/leads-visits-quotes.md` changed to match; notes 89 and 90
are for the next build.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 87 | Quotes | In point 5 we will not ask the tariff on the call. Dr. Amit Kumar has a residential meter; I proposed non-DCR panels to him, so it is not a business getting solar | Right: his quote has no subsidy because of the non-DCR panels, which Arka already handles (they switch the subsidy off, and the quote screen says so). No tariff question on the call. Still wrong: with no subsidy the PDF promises the PM Surya Ghar registration (step 2 of the steps page, a tick in the full quote); that step becomes the net meter application to Torrent or DVVNL. A true commercial connection is set from the bill at the meeting: the commercial tariff and the customer's GSTIN. The 27 Nov PDF says Commercial, as he said then: offered to redo it as a home quote | Row 5 corrected; the PDF fix waits for the next build |
| 88 | The first call | Tested in Anjali's account: on a new lead's first call Arka caught the call; on Connected it showed the first call form, on not connected it did not; he likes it. Asked: when Anjali owns a lead she can put a follow-up for a call and pick who will call; is that good, for every lead she owns? Can a sales executive do it too, or on every kind of lead? Review it as a neutral user; if right, keep it | Right, kept as built: Anjali and the CEO hold Give leads, so on the leads they work they pick who makes the next call; an executive's next action stays his own, and he asks Anjali for help when he needs someone else; on the sales team's leads Anjali watches, reminds or gives the whole lead, and never changes their follow-ups. It goes by who works the lead, not by its kind. One rule joins section 21: passing a follow-up on keeps its due day | Kept; the rule waits with section 21 |
| 89 | The quote PDF | When you code next time, change the logo in the quotation PDF to our new logo | Today the PDF draws the sun-and-panel logo with "SOLAR" in a gold pill (`app/assets/quote/logo.png`). At the next build it takes the new logo; asked to confirm it is the roof logo of the logo canvas (sheet 11A, whose mark is Arka's app icon), and for its horizontal file. On 1 Dec, 2:12 pm (R78) he named it: "the new logo that has our whole name". Taken as S7 of the logo canvas (ST GREEN with the sun, SOLAR ENERGY under it), saved as `design/stg-logo-s7.svg` and `.png` and drawn on the simple quote (note 119) | Next build; S7 to confirm |
| 90 | The app's pictures | Home and Jobs look the same in the app; change the Jobs icon to a better alternative | Home draws the house and Jobs the roof (`roof`), which looks like a house and like the app icon. At 5:35 pm (request R61) he asked for research first. Looked at: the hard hat (reads as site work only, while a job is mostly paperwork, DISCOM and subsidy steps, and `helmet` already stands for the hammer); a clipboard with ticks (`clipboard` and `tasks` already mean checklists and tasks); the 9-part ring of the job picture (right meaning, too thin at 24 px). Proposed: a new picture in the 3D finish, a tilted solar panel with a spanner across its corner (a system being built, a shape unlike the house); second choice, a customer file folder with a sun badge. Both drawn first for his pick and checked at 24 px beside Home, then a 5 second test with the staff: icons without labels. At 5:38 pm (request R62) he picked the file folder: drawn as `folder` in the 3D set (`design/new-look/art3d/folder.svg`, `png/folder.png`; generator `leads/gen/b_art3d.py`): a green folder with papers inside; at 5:39 pm (request R63) the sun badge was taken off | Drawn; goes on the Jobs tab at the next build |

## 28 Nov 2026, 5:52 pm: Home on a phone with the three navigation buttons

Request R64, from his photo of Home on an Android phone in button mode. For the next build.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 91 | The tab bar | How the app looks on phones: on a button mode phone it looks like this; is there a problem, and how will it look in gesture mode? | The tab labels (Home, My Day, Leads, Jobs, More) are cut off at the bottom. Cause: `ArkaTabBar` is 42 px high and lets the label hang below it (`OverflowBox`), counting on the bottom inset of a gesture bar or an iPhone; a button mode phone gives an inset of 0, so the label runs past the screen, more so with a larger phone font. Fix: the bar grows to fit the picture and the label at the phone's text size, with at least 6 px under the label when the inset is 0. Gesture phones and iPhones stay as they look today: the label's own room is taken out of the inset (the gap under the label is the larger of the inset less the label's room, and 6 px), so the bar grows only where there is no inset (asked at 5:55 pm, R65). Checked in screenshots for button mode, gesture mode and a large font. Also seen: the Home late line reads a job step's name as if it were a status ("the oldest Approved by the manager or owner: STG_2026_006, Kamlesh Yadav"): it should name the customer first and the step as a waiting ("Kamlesh Yadav: waiting for the manager's approval"); the Jobs counts on Home come from the sample data while Jobs are on hold | Next build |

## 28 Nov 2026, 5:58 pm: the app icon on the phone

Request R66. Concepts in `design/new-look/art3d/icon-concepts/`; waits for his pick.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 92 | The app icon | The app icon looks cheap on the phone, a white background with an icon on it, while WhatsApp, Instagram and the rest look good: research a new concept; the app icon should look good on the phone | Why it looks cheap: a white tile (the adaptive icon's background is white) with a small, detailed roof floating in it; the 12 panel cells, the thin edges and the gloss blur at 48 dp. What the good ones do: one bold colour fills the whole tile, one simple shape sits large in the middle, readable at real size and under any mask (circle on Realme and Oppo, rounded square elsewhere), plus a one-colour layer for Android's themed icons. Three concepts drawn and shown on dark and light home screens at real size: A, a green tile with the white roof, the panel (6 big cells) and the gold sun; B, a gold tile (the sun) with a green roof and the panel; C, a green tile with a bold white letter A shaped like a roof and a gold sun inside. C reads best at real size; A keeps the most of the logo. At 6:01 pm (request R67) he liked C and asked for two more like it: C2, the sun rising behind the A on a deep green tile; C3, the A with a small solar panel as its crossbar and a small sun in the corner (`concept-C2.svg`, `concept-C3.svg`) | Shown; waits for his pick among C, C2 and C3, then the icons are made by `tool/app_icons.py` at the next build |

## 29 Nov 2026, 3:01 pm: Build 20 on the phone: less clutter, and the next action

Request R69, from his photos of Build 20 (Aryan's day, Anjali's My Day, the Leads list, Pooja Mittal's lead page). The
solution is section 23 of `docs/leads-visits-quotes.md`, proposed; no code until his yes.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 93 | Lead card, Leads list, My Day, help requests | Do we need "Anjali's lead, given by Shravan"? I want the information but no clutter; the Leads list cuts off the customer name; the tabs on Aryan's day are cut; the follow-up descriptions do not need to show everywhere, no "military grade" descriptions on the list; a free hand | A row says who and what in one line and when in a word; the name first and whole; the rating as a picture; the due as "2d late"; the next action in a few words; whose only when not yours; how it came goes to Activity; the filters as chips that scroll; Arka's reasons as short labels (section 23, Part A) | Built in Build 19 |
| 94 | The next action | They can put any action by themselves, right? Can they exploit it? | Yes they pick the type, the time and (with Give leads) the person. Five ways round the Build 18 rules remain: a type swap resets the clock, a WhatsApp loop, typed visits counted as talks, typed WhatsApp talks, 3 second Connected calls; each with its fix (section 23, Part B) | Built in Build 19 (as section 24) |
| 95 | Anjali's My Day | (seen in his photo) 8 rescue calls at 2:53 pm | A bug of Build 20: the first rescue run caught up on 30 days of late follow-ups of the demo data. Fix: only those turned late in the last 2 days, at most 3 a day for each owner, from Arka | Fixed in Build 19: no help requests; one notice a day and Late with the team |

## 29 Nov 2026, 3:18 pm: the next action, Hand back, and Arka 2

Request R70. Proposed; built after his yes.

| # | Where | What he said | Solution | Status |
| --- | --- | --- | --- | --- |
| 96 | The next action | Make the guardrails for the next action and fix the UI and UX; even better UX; work more on a better solution for the next actions | Arka plans, people report: no free next action; no answer logs itself; Connected is the eight picks and the step is set; "Can't today" has three honest choices; the rules in the database (section 24) | Built in Build 19 (the no-answer strip with Undo waits) |
| 97 | Help | Instead of help like a call, maybe a request to take back the lead or transfer it back to Anjali; simple to do and understand | Hand back to Anjali (Take it, or Try once), Take back for Anjali on leads late 2 working days, Give as today; the word Help goes (section 24) | Built in Build 19 |
| 98 | The whole app | A concept for leads, the CRM, quotes, attendance, everything but Jobs, redesigned from scratch with what we learned, if it would be better | Restart the experience, not the code: eight ideas (one Today list, Arka plans, one customer record, the phone does the typing, a home for each role, four tabs, attendance in Today, labels not sentences), in three builds on the same engine (`docs/arka-2-concept.md`) | Proposed |
| 99 | Arka 2 | It is not about the UI as presented; it is about making the workflow smart; the design stays Sunlit only; smart and efficient in terms of process and workflow | A smarter workflow on the same engine: estimate first from the bill, the visit only to close, the customer acting on WhatsApp, follow-ups by signals, papers checked at the booking, attendance by the day's plan, in five builds (`docs/arka-2-concept.md`, rewritten) | Proposed |

## 29 Nov 2026, 4:02 pm: fix Arka first

| # | Where | What he said | What was done | State |
| --- | --- | --- | --- | --- |
| 100 | The whole app | No Arka 2 for now: fix our Arka, analyze and fix the bugs, make new demo data for the updated app, work on the leads workflow and whatever I asked, and the update from the app is not working | Build 19 (`docs/build-19.md`): the update read through the server function `release` (the repository is private); the next action of sections 23 and 24 with the rules in the database; Hand back; Late with the team in place of the rescue flood (note 95); less on the screens (note 93); a new demo story | Built; his two steps for the update wait |

## 1 Dec 2026, 10:41 am: the office pin, WhatsApp with the PDF, spot checks, the pointer, delete a quote, the front page

| # | Where | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 101 | Attendance | The office is at latitude 27.198554, longitude 77.933763 (27°11'54.79" N, 77°56'1.55" E, accuracy about 13 m). Within 50 or 100 m of it is the office; farther is outside | | To do |
| 102 | Quotes | Send on WhatsApp does not send the PDF, from the phone or from Windows. Sending on WhatsApp must send the PDF attached with the text | | To do |
| 103 | My Day | The spot checks come first among the tasks, and they clutter My Day: a person gets overwhelmed. Give them their right priority | | To do |
| 104 | Windows | The mouse pointer does not change (to the hand) on some places that can be clicked | | To do |
| 105 | Every screen | Check the screens for responsive problems like the tabs that were cut | | To do |
| 106 | Quotes | A quote cannot be deleted: there is no option for it | | To do |
| 107 | Quote PDF | The commercial quote's design is not final: what to show on it and what not | | To decide with him |
| 108 | Quote PDF | First in his order: the Sunlit quote's first page has too much to digest, the price and all on its face. A nicer front page | Three covers shown; he picked the Sunlit cover, then asked for something simpler (note 109) | Replaced by 109 |

## 1 Dec 2026, 11:38 am and 11:45 am: only design for now; the simple quote; rearranging pages

Only design work until he says otherwise. Notes 101 to 107 stay notes; the fixes made for them before this message wait on the branch `check/b20` and are not merged.

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 109 | Quote PDF | Not good: make it simple and good looking. Page 1: the customer's name and all, then the parts table directly, the price even simpler; no units or savings on it. The table in one order on every row (the brand first, then TOPCon, 4 sq mm and so on; the cables were reversed). No art of ours: only professional, not flat, pictures, if any. Page 2: You book, we do the rest, and the paying scheme | `design/new-look/quote/simple`: page 1 the customer, the system, the parts table (part, make, specification, quantity, warranty) and the price as three lines; page 2 the six steps, how you pay us, Ready to book, the terms. No pictures. Redrawn at 11:56 am (R75): the step icons back, no Paperwork row, no warranty column (a gold band), JSW as the structure's make, contrast and depth (the deep green band, a green table head, the total on deep green, soft shadows). Page 1 redrawn again at 12:12 pm (R76): the table and the warranty kept; the header without the green band (the name in big dark type, the size beside the app's 3D house, no chips); the price as one sum: You pay us, minus Subsidy you get back, equals Your real cost, the answer on deep green. Both pages redrawn at 12:35 pm (R77): the table a little roomier; the warranty as one slim row of years (panel performance, panel product, inverter, the JSW ZAM structure); the price sum bigger, closing page 1, with the central and UP shares under the subsidy and one strip on when it comes; How you pay us as three shares of one bar (35%, 50%, 15%), no amounts; Ready to book with the executive on the lead, else Anjali (note 112); no Keep ready line. Redrawn at 2:12 pm (R78): the strip under the price removed; the price redesigned as two figures, You pay us and Your real cost on deep green, with the subsidy as a gold tag on the line between them; Residential under the system type; the new S7 logo on both pages; Ready to book with the person picked in the quote form, the sales executive's picture beside his name, or the office number beside a phone (note 118). Redrawn at 2:28 pm and 2:33 pm (R79, R80): Sunlit's green, #1F6B3A, in place of the logo's greens (note 120); the price simple and smaller: two big figures with plain words under them in one white card; the warranty as a plain row of years under its own caption (note 121); the six step cards on page 2 back to their size before R77. Redrawn at 3:03 pm (R81): the Sunlit card's colours (forest #2E7D32, gold for the net cost; note 120) and the warranty and the price from scratch, small, three ways for his pick (note 122). He kept versions A and C (R82), and at 3:56 pm (R85) said pages 1 and 2 are final for now (note 133) | Approved 1 Dec, 3:56 pm, for now (note 133) |
| 110 | Quote PDF | An optional page 3 on the ZAM and SS structure, our USP: propose a design flow | The flow proposed in the chat; drawn after his yes on 109. At 3:45 pm (R84) he asked for a rough sketch: note 132 | A rough sketch shown (note 132) |
| 111 | Quotes | He can rearrange or remove pages of a quote | Asked again on 1 Dec, 2:12 pm (note 114) | Noted for later |

## 1 Dec 2026, 12:35 pm: who the customer calls, and no AI slop

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 112 | Quote PDF | The contact on the quote is the executive who is talking to the customer; otherwise, by default, Anjali's number, the one ending in 01 | In the design (`gen/qdata.py`, `contact()`): the executive the lead is with, with his own number, or else Anjali at ST Green, 97626 69501. The on-grid sample shows Aryan (his number is a blank until it is known), the hybrid sample shows Anjali. In the app: the lead's executive and his phone from People, else the default contact, a quote setting | Replaced by 118 |
| 113 | Every design | "I don't like the AI slop things": nothing that is filler or generic. Called slop so far: a Paperwork row in the parts table, the price written as bill lines, the green band with a label and chips, the Keep ready list of papers | Kept as a rule for every design and doc: each element must carry information the customer needs; no filler rows, no repeated labels, no decoration for its own sake (`docs/HANDOVER.md`, section 9). On 1 Dec, 2:12 pm he also called the strip under the price (a bank picture with a sentence on when the subsidy comes) slop | A rule |

## 1 Dec 2026, 2:12 pm: the quote maker in the app (notes; only the drawn parts are done)

Notes for the quote maker in the app, to build when he says so. Only design is done now (R74): the logo, the segment under the system type and the contact on page 2 are drawn in `design/new-look/quote/simple`.

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 114 | Quotes | He can rearrange the pages of a quote and choose which pages it shows (with note 111) | | Noted for later |
| 115 | Quote form | Earthing: copper bonded or a GI rod, each 1, 2 or 3 m, chosen while making the quote | | Noted for later |
| 116 | Quote form, Settings | ACDB and DCDB: the make chosen while making the quote (Havells or Waaree), and makes added in Settings, Quote Maker | Today the PDF prints "Havells or Waaree" | Replaced by 127 |
| 117 | Quote form | The kind of system, on-grid, hybrid or off-grid, and the segment, residential or commercial, chosen in the quote form; the segment shown quietly on page 1, under the system type | Drawn: "Residential" under "On-grid rooftop solar". Off-grid was switched off on 26 Nov (R53, shown as Being built); this brings it back: to confirm when built, since off-grid needs its own parts and steps | The drawing shown; the form noted |
| 118 | Quote form | Whom the customer calls: any person picked while making the quote (Shravan, Anjali or an executive) with his own number, or just the office number, which is Anjali's (97626 69501). The person shows with the person picture | Drawn (`gen/qdata.py`, `contact()`): the sales executive's 3D picture, his name and number; for the office, a phone with ST Green office and the number. On-grid sample: Aryan (his number a blank); hybrid sample: the office. In the app: a Contact on the quote picker, the people from People with their phones and the office number; the default the lead's executive, else the office. Replaces note 112 | The drawing shown; the form noted |
| 119 | Quote PDF | Use the new logo, the one with the whole name | S7 of the logo canvas (ST GREEN with the sun, SOLAR ENERGY under it) on both pages, 80 px high on page 1 and 62 on page 2; files `design/stg-logo-s7.svg` and `design/stg-logo-s7.png`; answers note 89 | Drawn; S7 to confirm |
| 120 | Quote PDF, every design | "Is this green from our Sunlit design? Use our Sunlit green" (2:28 pm, R79) | It was not: the quote used the logo's greens (#1B5E20 and #2E7D32, with a gradient). First changed to the app's `tint`, #1F6B3A: wrong too, he asked again at 3:03 pm (R81) for "the proper Sunlit green". The Sunlit card (`design/new-look/quote/Sunlit.png`) names it: forest #2E7D32 for what is ours (its green button, its step circles), with deep green, gold and cream. The quote uses the card's colours now, flat, with no gradient; written into the Sunlit rules (`design/new-look/README.md`, rule 2) | Done in the design; forest to confirm |
| 121 | Quote PDF | "Keep the price simple, not a pie chart; redesign the warranty, it looks ugly" (2:33 pm, R80) | The price as two big figures with plain words under them in one white card: what he pays us (the discount as a tag) and, in green, his real cost after the subsidy comes back to his bank. The warranty without its gold band: a caption like the other sections and the years in a plain row. A ring for the price was drawn first and dropped | Replaced by 122 |
| 122 | Quote PDF | "It's the same design with a different colour. Make the price smaller and put the subsidy also. The warranty too: you just changed the colour. The page below the name should not feel cluttered and so much: font size and section sizing according to that. Redesign pricing and warranty from scratch" (3:03 pm, R81) | Page 1 closes in one of three ways, each drawn from scratch and small (`gen/qsimple.py`, `close_a`, `close_b`, `table_foot` with `close_c`; the sheet `Simple-options.png`). A, side by side (drawn as `Simple1.png`): the warranty and the price as two short lists in one row under the table, no boxes, the three figures (price with GST and fitting, the subsidy back to his bank, his net cost) with the net cost on gold. B, three small tiles: you pay us, the subsidy, the net cost on gold; the warranty as small tags. C, the price inside the table: the table ends with the three figures on cream; the warranty as one line. The table sits nearer the name and a short table gets roomier rows, so the page is two things under the name, not three. At 3:25 pm (R82) he liked A and C: both are kept as front page versions (`Simple1.png` and `Simple1-C.png`, the sheet `Simple-versions.png`), B is dropped | A and C liked; changed by notes 124 to 126 |
| 123 | The app's look | Found while answering R81: the app's green (the `tint` token, #1F6B3A, from the look approved on 23 Nov) is not the Sunlit card's forest #2E7D32 | Nothing changed in the app (only design now, R74). To decide with him: the app's buttons and links move to forest, or stay as they are | To decide with him |

## 1 Dec 2026, 3:25 pm: versions A and C, the net cost that must not mislead, the front page as a choice

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 124 | Quote PDF, every quote | Marking the net cost is good and stays, but people read it as all they have to pay, with us handling the subsidy. Choose the wording, the labels and the size accordingly | A rule for the quote, in the design and later in the app: the full price is named "You pay us" (with GST and fitting) and is the strongest figure; the subsidy is "Subsidy, comes back to your bank"; the net cost is marked on gold, named "Net cost after the subsidy", and is never the bigger figure. Drawn in both versions (`gen/qsimple.py`: `PAY_WORDS`, `SUBSIDY_WORDS`, `NET_WORDS`) | Shown, waiting for his word |
| 125 | Quote PDF | Highlight On-grid and Residential subtly. In version C the price is good but its text is cluttered: put the words below the number | The kind of system and the segment are two soft green tags under the kW (On-grid or Hybrid, Residential or Commercial). In version C each figure has its words under it, the discount tag beside the price | Shown, waiting for his word |
| 126 | Quote form, Settings | "I can choose the front page version too, in the settings or in the form, at the end, in Advanced or More, something like that" | For the app, not built (only design now, R74): the front page version, A side by side or C the price inside the table, has a default in Settings, Quote Maker, PDF, and can be changed for one quote at the end of the quote form, under More. With notes 111 and 114 (the pages of a quote) | Noted for later |

## 1 Dec 2026, 3:35 pm: one make for ACDB & DCDB, cable lengths, the commercial front page

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 127 | Quote PDF, quote form, Settings | ACDB and DCDB: one make in a quote at a time, Havells or Waaree, chosen while making the quote. In Settings he adds more makes (such as Polycab) and sets which is the default. Written with the & sign: ACDB & DCDB | In the design: the row reads "ACDB & DCDB" and names the quote's own make (`db_make`, else `DB_DEFAULT` in `gen/qdata.py`): Havells in the home samples, Waaree in the commercial one. For the app, not built (only design now, R74): the make is a pick in the quote form, filled with the default; Settings, Quote Maker, Products holds the list of makes with Add a make and a default mark. Replaces note 116 | Drawn; the form and Settings noted for later |
| 128 | Quote PDF, quote form | The cables' lengths can be typed by hand in the quote: metres with a comma, AC then DC | In the design: the Cables row's quantity is "As needed", or the two lengths in the order of its specification ("AC and DC"), such as "25 m, 60 m" (`cable_qty()`; the commercial sample shows it). For the app, not built: two optional fields in the quote form, AC metres and DC metres | Drawn; the form noted for later |
| 129 | Quote PDF | Design the commercial front page for a commercial site, with no AI slop: a commercial site gets no subsidy | Drawn in both versions (`Commercial1.png` is A, `Commercial1-C.png` is C, the sheet `Commercial-versions.png`; the sample `commercial` in `gen/qdata.py`): the same page with nothing added. The subsidy and the net cost are gone, so the price is one figure on gold, "You pay us, with GST and fitting"; the tags read On-grid and Commercial; the picture beside the kW is the app's 3D solar roof in place of the home; the panels read non-DCR. Open, for him: page 2 for a commercial site (today's six steps name the PM Surya Ghar registration and the subsidy), and whether a commercial quote shows the price before GST and the GST apart. Part of note 107 | Shown, waiting for his word |

## 1 Dec 2026, 3:45 pm: page 2, the picture on the commercial front page, a rough sketch of page 3

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 130 | Quote PDF, page 2 | How is the second page looking: Sunlit, less cluttered, icons if needed without cluttering; icons on the payment stages; remove every AI slop line it has | `Simple2.png`: the three payments are three soft tiles under the three columns of steps, each with its picture from the app's 3D set (the coin at booking, the box before dispatch, the tick after installation), the share and when it is due; the line under the title ("Six steps, from your yes...") is removed; the terms are cut to what binds (valid until, the subsidy is the government's, the DISCOM's own fees are extra, the makers' warranties). The six step cards, the ways to pay and Ready to book are as they were | Shown, waiting for his word |
| 131 | Quote PDF, page 1 | Remove the solar roof art beside the system size on the front page | Removed from the commercial front page: the kW and its two tags stand alone at the right (`Commercial1.png`, `Commercial1-C.png`). A home quote keeps the app's 3D home beside the kW; to confirm that he meant only the commercial page | Done on the commercial page; the home picture to confirm |
| 132 | Quote PDF, page 3 | A rough sketch of page 3: our ZAM structure, the SS nuts and bolts, and proper installation and service, which make us different from local vendors | `Sketch3.png` (`page3_sketch()` in `gen/qsimple.py`), a sketch and not a design yet: the heading "What a cheaper quote leaves out"; two cards with a photo each, Structure (JSW ZAM coated steel, 25 year warranty, the zinc, aluminium and magnesium coat, cut edges that seal, 160 mm sections) and Nuts and bolts (stainless steel: no rust, still open after years, no rust marks), each ending with what a low quote often has; two soft cards, How we install and After we install, three points each; the note "Comparing quotes? Ask each vendor what the structure and the nuts and bolts are made of." Lines marked "to confirm" are drafts: our own trained team, a second person's check before handover, service for 5 years, one number for any problem. Needed from him: two photos (a ZAM structure on a roof, an SS nut and bolt close up) and his own points for installation and service. Answers note 110 (SS is the nuts and bolts) | Replaced by the second sketch, note 136 |

## 1 Dec 2026, 3:56 pm: pages 1 and 2 final for now; notes for the app; page 3 after the SolarSquare brochure

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 133 | Quote PDF | "Yes, finalize these 2 pages for the quote design for now" | Pages 1 and 2 of the simple quote are final for now, as drawn in `design/new-look/quote/simple`: page 1 in versions A and C, for a home and for a commercial site, and page 2 (notes 109, 122, 124, 125 and 127 to 131). Written up in `design/new-look/README.md`, the last section. Design only: the app's quote PDF follows it when he says so (R74) | Approved 1 Dec, 3:56 pm, for now |
| 134 | Leads, visits | In place of the spot check: whenever a visit is completed, Anjali gets a task, in its category as we have them, to call that customer and ask how it went and whether there was any problem. Proper short terms in the UI, not his whole lines. The same day or the next day: our choice | For the app, noted and not built (only design now; a change of workflow is written as a solution first). In short: when a meeting ends, Arka gives Anjali one task, **Visit feedback**, under her calls. Due the same working day when the meeting ended before 4 pm, otherwise by 12 pm the next working day. She calls and picks one: Went well; Has a concern (with a note, shown to the CEO on Needs attention); Visit did not happen (shown to the CEO, the visit marked Disputed). No answer is a try: after 3 tries the task closes as Not reached. One task per visit, never for a technical survey. The Monday spot checks of Build 18 stop. Worked out in full as section 25 of the solution, part 1 (note 138) | Approved 1 Dec, 10:56 pm (note 139): section 25, part 1; built when he says so |
| 135 | Leads | The workflow for taking a lead and helping (Hand back, Take it, Try once, Take back, Remind; section 24 of the solution, Build 19) will be reworked with him | Nothing changed. To be worked out with him when he raises it. He raised it at 10:40 pm (note 138) | Approved 1 Dec, 10:56 pm (note 139): section 25, parts 3 and 4; built when he says so |
| 136 | Quote PDF, page 3 | He shared SolarSquare's brochure: take inspiration for page 3, stay Sunlit or propose something that goes with our quote, "see how they do it" | Read (20 pages). What it does well, taken as ways of showing, never as its words or pictures: the customer's own question as a heading; real photos, the faults marked on them; one photo of the structure with its points marked on it; a side by side with other sellers, their own column marked; big figures; a plain list of what is and is not covered. The second sketch (`Sketch3.png`, `page3_sketch()` in `gen/qsimple.py`): the heading "What holds your panels up for 25 years?"; one wide photo of our own ZAM structure with three points marked on it (JSW ZAM coated steel with its 25 year warranty, stainless steel nuts and bolts, 160 mm sections); a table, ST Green beside what a low quote often has, four rows (structure, nuts and bolts, installation, service), our column marked, with the tick and the cross of the app's 3D set; the note "Comparing quotes?". The installation and service rows are drafts marked "to confirm". Needed from him: one photo of a ZAM structure from below with a joint and its bolts in view; what is true for installation and for service, on our side and on a low quote's; and, if he has them, two or three photos of rusted structures or bolts on other roofs, for a strip above the table | A second sketch shown; his points and photos wait |

## 1 Dec 2026, 10:40 pm: the hot-dip warranty; the workflow after a visit

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 137 | Quote PDF | The hot-dip structure's warranty is 15 years, for now | In the design: a quote with the hot-dip structure shows "JSW hot-dip structure, 15 years" with its warranties (`warranties()` in `gen/qsimple.py`; the hybrid sample). ZAM stays 25; Pre-GI has none. In the app: a quote default, with the others | Drawn; the app's default noted for later |
| 138 | Leads, visits | After the visit Anjali calls the customer; then should the executive and Anjali both work the lead with good coordination, getting context from the follow-ups even when they do not talk? "Is this the thing we should implement? Critique it or analyse this feature. Or just calls sometimes?" And: "I am not satisfied by the flow of asking Anjali to call and giving them back. Find me solutions for these" | Answered in the chat and written as section 25 of `docs/leads-visits-quotes.md`, proposed, no code. In short: a feedback call after every completed meeting (not a sample), under 2 minutes, with four results (Went well, Has a concern, Visit did not happen, No answer); not two owners: the lead stays the executive's, and a two-line brief made by Arka with a Talked today warning lets anyone pick it up; Hand back is replaced by a cover call (one call by Anjali, the lead never changes hands, started by a follow-up 2 days late, by leave, or asked by the executive) and by Give up the lead for the rare real handover; the pair model (the telecaller makes every call) kept for later. Six decisions with defaults. With notes 134 and 135 | Approved 1 Dec, 10:56 pm (note 139) |

## 1 Dec 2026, 10:56 pm: section 25 approved; leave; live location

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 139 | Leads, visits | "I say yes to all, and also no AI slop in the UI cluttering it; and after 4 we can ask the lead the next day by 1" | Section 25 of `docs/leads-visits-quotes.md` is approved and locked, with his change (a meeting that ended after 4 pm: the feedback call is due by 1 pm the next working day) and a rule for its screens, written there as On the screens: a row is one line with a fixed short label (Visit feedback, Cover call, Concern: price), the brief only on the lead's page and two lines at most, results as tiles of one or two words, reasons as picks, no helper text. Not built: only design since R74; it is built when he says so | Approved and locked; the build waits for his word |
| 140 | Attendance | "Should we have a leave in attendance: they can put themselves on leave, or the CEO can put anyone on leave from the app?" | Answered yes, and proposed in `docs/attendance-leave-and-live.md`, section 1, no code. Today there are requests for late, early and away, but no day of leave: the day counts as absent and cover starts an hour after the office opens. Proposed: Ask for leave (days, full or half, a reason pick) as a request to those who approve attendance; Put on leave by them for anyone, at once; a same-morning request starts cover at once. An approved leave shows On leave, starts cover from the morning as cover calls, lists the visits booked on those days to move or give, and marks the name wherever a person is picked. Five decisions with defaults (Anjali's backup among them) | Proposed; waits for his word |
| 141 | Attendance, location | "Without paying extra money can we live track the executives' location, or have a switch: only when we want, I switch the live location on from my side and see their live location for that period?" | Answered yes, with no extra money, and proposed in `docs/attendance-leave-and-live.md`, section 2, no code. Today (note 46): stops only, from check-in to check-out, Last seen and the day's stops, kept 7 days, not a live map. Proposed: Live on demand, for one tracked and checked-in person, for 15 minutes, 1 hour or until check-out; the phone learns of it at its next sync (the location service already runs) and sends its position every 15 seconds; a map on the phone and the PC; the notice on the person's phone says Live is on; each switch-on is logged; positions kept 7 days. Limits said plainly: phone on with data, Arka not swiped away, a fake GPS app to be flagged. Checked on 1 Dec: the Supabase Free plan and OpenStreetMap's map for light use cover it. Five decisions with defaults | Replaced by notes 142 to 146 (his answer of 11:09 pm) |

## 1 Dec 2026, 11:09 pm: live location only for him, also after a swipe; the trail every 5 minutes

At 11:19 pm he added: "don't code it yet, just find solutions for this". Nothing is coded; the plan is
`docs/attendance-leave-and-live.md`, section 2.

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 142 | Attendance, location | "Yes, only I can see the live location for now, and I can switch the live location feature on and off, or the owner, from my settings; for now it's off" | His decision, written into section 2: live is seen by the CEO only, through a right of its own (`location.live`, the owner role); one switch, Live location, in his Settings, off. The periods and the person by person switch of note 141 are dropped: with the switch on, the phones send live positions only while his map is in front of him, and fall back to the trail by themselves | Decided by him; the plan proposed, no code |
| 143 | Attendance, location | "My employees know that on the office phone we can see their live location, for security and company policy, or customers too, so nothing is hidden; I just don't want any switch in the app" | Nothing in the staff's Arka turns tracking on or off: no switch, no page. What Android always shows and no app may hide stays: the standing notice of the location service and the location mark, with the same words whether he looks or not. The rule stays in writing, signed once, and names the hours | Decided by him; the plan proposed, no code |
| 144 | Location | "Do something about that: I can switch the live location on even if they swipe it from the background, like any time I want" | Four layers, in section 2: a location service of its own that does not need Arka's screen; it starts again by itself (closed for memory, the phone restarted, Arka updated, a check every 15 minutes); a high-priority push wakes it when his map opens; each office phone set up once (location Allow all the time, battery with no restrictions, and on Xiaomi, Redmi, Poco, Oppo, Vivo and Realme also Autostart on and Arka locked in the recent apps). A phone check on People. Said plainly: a Force stop, location turned off, a phone that is off or has no data cannot be beaten by any app; he then sees Silent since, the last position and the reason, and gets one notice. A fake GPS app is flagged. Android's rules checked on the web the same day (the links are in the section) | Proposed; waits for his word |
| 145 | Location | "It shows on a map, for free, the live location, asap"; "it should be asap and accurate and live" | A map in Arka on the phone and the PC, drawn from OpenStreetMap, with Open in Maps as the fallback. Fast: the map opens at once with the last positions, a live pin expected in under 10 seconds on a good network, then every 5 seconds while moving (to be measured on the office phones). Accurate: GPS with Wi-Fi and the mobile towers, each position with its accuracy circle and its age. No cost: the Supabase Free plan, the Firebase push Arka already has, OpenStreetMap for light use. Until it is built, a stopgap at no cost: Google Maps Location sharing from each office phone to his Google account | Proposed; waits for his word |
| 146 | Location | "For telecaller and manager it shows where they were every 5 mins, like it was previously, and me too, so we have some knowledge where they are" | Read as: the telecaller, the manager and he keep seeing the tracked people's trail, which is how it is built (the right `attendance.view_all`). One change proposed so that 5 minutes is true: today the phone sends its stops and otherwise one position every 15 minutes; proposed is one every 5 minutes, so Last seen is at most 5 minutes old, Silent shows after 10 minutes and the day has a path between its stops. Six decisions with defaults in the section (the hours of tracking, the make and model of each office phone among them) | The step set to 10 minutes by note 147 |

## 1 Dec 2026, 11:32 pm: the trail every 10 minutes, leave approved, office phones at any hour, the map screens, a lead code

| No. | Area | What he said | What is done | State |
| --- | --- | --- | --- | --- |
| 147 | Location | "For trail do 10 mins" | The trail is one position every 10 minutes (15 today; 5 was proposed), a number in his Settings. Last seen is at most 10 minutes old; Silent stays at 20 minutes, two positions missed. In `docs/attendance-leave-and-live.md`, section 2 | Decided by him; not built |
| 148 | Attendance | "Leave: yes, on me" | Read as: yes to leave as proposed, and Anjali's backup on her leave is him. Section 1 of `docs/attendance-leave-and-live.md` is approved with its five defaults (those who approve attendance put anyone on leave; half days; the four reasons; up to 15 days in a request; the CEO as Anjali's backup) | Approved; the build waits for his word |
| 149 | Location | "For live locations it's the office phone, so 24x7, because I can't risk my office phone getting... (read as: lost or taken)" | Office phones are tracked at any hour. The location service runs day and night; after check-out the phone still sends a position every 10 minutes and answers live, and only the CEO sees that part (the trail of those who see attendance stays within check-in and check-out). The notice on the phone changes to "Arka is sharing this office phone's location". The written rule must say any hour, home and Sundays included. The silence notice comes in office hours only | Decided by him; not built. To confirm: only he sees the phones after check-out |
| 150 | Location, design | "Yeah, let me see the map screen" | Seven boards drawn in Sunlit, in `design/new-look/live/` (generator `design/new-look/leads/gen/b_live.py`), shown in the chat: `LiveMap` (Last seen with List and Map; his map with Live on), `LivePerson` (one person live: the trail dotted, the live tail solid, speed, accuracy and battery, Call, Open in Maps, the stops), `LiveSilent` (since when, the last position, the reason), `TrailDay` (what the manager and the telecaller see), `LiveSettings` (the one switch, the trail's step, each office phone Ready or Fix), `LivePins` (the pin and its six states), `LiveWindows` (the PC). The map in them is a sketch that stands in for OpenStreetMap's. Added while drawing: the battery level with each position | Shown; waits for his word |
| 151 | Leads | "Note one more thing: a proper lead code number, or what you say a serial number, with maybe alphabet and numbers, that are not hard, and we can easily find by them too" | Noted, not built. Today a lead has no number of its own (a quote file has STG/Q/26-27/0124, a job has its number). Proposed: a lead code of one letter and a running number, L1042. The database gives it when the lead is made; it never changes and is never used again (not when the lead is given on, reopened or won); the leads that exist are numbered in the order they came, from L1001. Shown beside the name on the lead's page and in every list; found by typing it, with or without the L, wherever leads are searched; only digits after the letter, so nothing to mistype. To decide: this short form or one with the year (L26-1042), and whether the code is printed on the quote PDF | Noted; waits for his word on the form |
| 152 | Leads, remarks | "Can we add this message template while writing the follow-up, so like a button while typing or logging that pastes this template?" (2 Dec, after the remark guide: what the customer said; Concern; Promised; Next: who, what, which day) | Noted for the next build, not built. A small Template button beside every remark box (the sheet after a call, Log, End the meeting, the feedback call, Can't today) puts the four lines into the box with the cursor on the first: "Customer ne kya bola: ", "Concern: ", "Promised: ", "Next: ". What the person already typed stays; the button adds nothing twice. Where Arka already knows a part (the concern picked, the next step it set), it is filled in. Saving with a line left blank is allowed, but a remark with no name and no day gets one quiet line "Add who and which day" (a hint, not a block, so a real note is never stopped). The template text is a setting (note 153) | Noted, next build |
| 153 | Leads, remarks | "Also this guide you made, the latest one, in the app for the employees, and I can edit this guide or template message" | Noted for the next build, not built. The remark guide (the format, the seven cases with Galat and Sahi, the three checks: the customer's words, a name, a day) lives in the app: a "How to write" link under every remark box opens it as one page, and More, Help has it too. Shravan edits both in Settings, Sales, Remarks: the template (one line each, in any language) and the guide (plain text with its examples). Arka starts with the 2 Dec Hinglish guide as written in the chat; a change reaches every phone with the live feed, no new build. Stored as a setting in the database like the other texts, so old phones keep working | Noted, next build |
| 154 | Location, map | "Map zooming is not proper" (2 Dec, testing Build 20) | Noted for the next build, not built. To check on the real phones and the PC, on Last seen, the person's day and the live map: the first fit (one pin zooms in too far, pins far apart zoom out too far, the office pulling the view away), pinch and double tap, a zoom range with sensible limits (no blank tiles past street level), + and - buttons and the mouse wheel on the PC, and a button to fit everyone again after panning. The map must not jump back while he pans when a live pin moves. His exact screen and what went wrong to be asked | Noted, next build |
| 155 | Leads, visit | "The CEO can start the trip; I don't know which employee can start the visit trip; it should be for the sales executive, right?" (2 Dec, testing Build 20) | Yes. Found in the database: the visit's steps (Start the trip, I have reached, start the meeting, End the meeting) are allowed for the visit's executive and also for anyone who gives leads or sees all leads (`private.visit_for`), so the CEO and Anjali can start an executive's trip from their own phone, which puts the wrong person's time and place on it. For the next build: the trip and the meeting only by the executive the visit is booked for, and the buttons hidden for everyone else. The CEO, the manager and Anjali keep what is theirs: confirm, move, give the visit to another executive (who then starts it), and close a meeting left open | Noted, next build |
| 156 | Location, the day on the map | "The trip on the map: either you capture the trip of a visit, and normally just have the data of a ping every 5 to 10 minutes stored, so if we want to see where they were at any time we can see it; but the UI should not clutter, because there will be a lot of pings: only when I want to see a specific time I see that on the map, not every ping on the map. The thing is not robust. So either you have a robust solution for that, otherwise live location is fine" (3 Dec, testing Build 20) | Found: the day screen draws every 10-minute position as a ring joined by a dotted line. With real positions, each off by tens of metres, a day of 50 to 60 rings is a tangle, and the dotted line says nothing true about the road. The answer is section 4 of `docs/attendance-leave-and-live.md`, proposed, no code: every position is stored as today, and the map draws only three things: the stops, each visit's trip as one line (a position a minute from Start the trip to I have reached, with its minutes and km), and one pin for the time he picks on a time bar under the map. Board: `design/new-look/live/DayMap.png` | Proposed; waits for his word |
| 157 | Location, live | "It's just that when the location changes it updates the live after a minute, like the real live location: if I am going to other places and moving, it will update after a minute" (3 Dec) | Read as: the live pin moves about once a minute and should move like a real live location. Built in Build 20: while his map is open a moving phone sends every 5 seconds, a standing one every 30, and there is a safety send once a minute. A pin that moves once a minute means only the safety send arrives: on that phone the position stream goes quiet in the background, or the phone reports no speed so Arka takes it as standing. For the next build (section 4 of the same doc): in live the service asks for the position itself every 5 seconds and sends on any move of 10 m, whatever the speed reading; the pin shows its age in seconds; measured on each make of office phone. To confirm with him: that a minute is too slow, not what he wants | Noted, next build; one question asked |
| 158 | Quotes, PC | "The UI of Remove in the quote on the PC is not fixed" (3 Dec) | Found on the PC's quote file: Remove or Withdraw is a bare word at the top right beside Finish later, far from the option it removes, and the builder's menu has a second "Remove this option" with other words; both open a phone sheet on the wide screen; Finish later is there twice; no screenshot test covers it. For the next build: one Remove, on the option's own tab (its menu: Remove option B in red, or Withdraw option A for a sent one), a centred dialog on the PC, Finish later once, and a PC screenshot test. A photo of what he saw is asked | Noted, next build |
| 159 | Leads, the follow-up record | "The follow-up options are not clear: some I see on the top of the lead page and some message I see in the Activity; when we log something it splits into 2." "Now rework the UI and the follow-up logging system, what we log and the thing we log: make a smart solution for this, or a design, without coding yet" (3 Dec) | Found: one talk is recorded in three places (the picks go to the lines under the name and under the buttons, the typed words to the Activity as a grey box under a title, the next step to the Next action card); a follow-up can be answered from five places through three different sheets. The answer is section 26 of `docs/leads-visits-quotes.md`, proposed, no code: one talk is one update with the same four parts (where the customer stands, the concern, what we promised, the next step), made by taps and written as one sentence by Arka; one Update button and one sheet; one row in the Activity. Boards: `design/new-look/followup/` (`LeadPageCompare`, `LeadPage2`, `LogSheet`) | Proposed; waits for his word |
| 160 | Leads, the lead page on the phone | "Again on the phone the lead page is cluttered, on the top specially: there is a message of what to do right under the name, not good UI" (3 Dec) | Found: the phone's lead page says the same things in up to six places before the Activity starts (two lines under the name, the chips, the Next action card, four lines under its buttons, Progress with To win, Why Hot), and the Activity starts a screen and a half down. In section 26: the name with one quiet line; the Next card with two buttons; one Last update card; a small row of actions; Progress as one strip; then the Activity, on the first screen. Nothing under the name says what to do | Proposed; waits for his word |
| 161 | Visits, who may do what | "Why is Aryan having the power to set a visit for Gaurav, and why is the CEO starting the trip for the executive?" (3 Dec) | Found: booking a visit for someone else needs the right to give leads, which an executive does not have; but the step "Cannot go" of a visit (`visit_hand_over`) lets an executive give his own visit straight to any other executive, with only a reason. For the next build: an executive never puts a visit on another executive. Cannot go sends the visit back to the office with the reason: Anjali, or whoever gives leads, picks who goes, and the visit shows "needs an executive" until then. The CEO starting the trip is note 155: the trip and the meeting only by the visit's own executive | Noted, next build |
| 162 | Jobs, Outside work | "Remove the office trip (Plan a trip) system" (3 Dec) | Noted for the next build: Plan a trip goes from the app: the button on Outside work and on a job's steps, waits and issues, the take-along list and the trip pages. Asked, since Jobs are on hold and this is their screen: does Outside work itself (the list of tasks at the DISCOM offices, the banks and the portals, by place) stay as a plain list, or go from the menus too. The database functions stay as they are until Jobs come back | Noted, next build; one question asked |

## Build 16: what to test (leads, the visit, quotes, the technical survey; 25 Nov 2026)

Install the new "Latest test build" (Arka offers it on opening; on the PC unzip it as before). Logins:
9000000001 Shravan (CEO), 9000000002 Gaurav and 9000000005 Aryan (sales executives), 9000000004 Anjali
(telecaller), 9000000006 Akansha, 9000000007 Pankaj, 9000000008 Saurav (technical surveys). Passwords are not
written here: Shravan sets a new one in More, People, or the "Make or reset a login" workflow does.

| # | As | Check |
| --- | --- | --- |
| 1 | Anjali | A new lead: the first call form in the call sheet (bill, size from the bill, system, phase, structure, own house, loan pre-check); the rating shows Hot, Warm or Cold beside the name |
| 2 | Anjali | Details: Location line. Copy a WhatsApp location link (or a plus code) and tap Paste location: the check card says how far from the office; save. Ask on WhatsApp opens the chat with the message. On the phone, from Google Maps: Share, then Arka, with the lead open |
| 3 | Anjali | Book a visit with Aryan for today on a lead with no location: Arka asks once to ask for it on WhatsApp |
| 4 | Aryan (phone) | My Day: the visit is one row with Leave by and the next step. On the lead: Call first, then Confirmed; Start the trip (Maps opens the route); the bar above the tabs follows you to any screen; I have reached; Start the meeting with a photo |
| 5 | Aryan | Another time on the visit asks who asked for it; two moves by the customer show as a risk in Why Hot |
| 6 | Aryan | End the meeting: closed until the requirement is saved and the photos are in (house front, two roof corners, the meter), or "The customer did not allow photos" with a reason. Pick how ready, then the quote: I make it, The office makes it, or Make it now (opens Make the quote, price typed) |
| 7 | Shravan | More, Quote desk (Windows: Quotes): the request from 6 with its due time (7 pm if asked before 4 pm, else noon next working day); Give to Gaurav; as Gaurav, Being made, then make the quote not sent: it shows Ready, and Aryan gets Send the quote |
| 8 | Aryan | A meeting left open closes at 8:30 pm as No result given and shows in Needs attention; the lead page asks for its result |
| 9 | Aryan | After a call that is not the first: Still to ask, for the rating (own house, the bill, decides when) |
| 10 | Aryan | Activity: a visit is one line ("Site visit 25 Nov, 42 min, Not verified"); a tap shows its steps |
| 11 | Aryan | Close a lead with a reason: the reason files it as Lost, Nurture or Disqualified |
| 12 | Saurav (phone) | A technical survey asked from a lead: a push; on it, Start the trip, I have reached, the guided form, then the result |
| 13 | Shravan (Windows) | Visits: the day by executive, the surveys, and To check (Not verified, no photos, pin moved over 1 km) |
| 14 | Anjali (Windows) | Call on a lead: her phone (signed in with Arka) dials; without a phone the number shows as before |
| 15 | Any (phone) | With Arka closed: a new lead (Anjali), time to leave (the executive) and a quote request (Shravan) arrive as pushes |
| 16 | Any | On opening while a newer build is out: the popup with What is new, at most 3 times a day; Later works |
| 17 | Any | The new look everywhere (lighter ground, one green, hairline cards), Jobs included, with the label that Jobs show sample data |

Added on 26 Nov (request R41, the last agreed items for leads and quotes; same logins):

| # | As | Check |
| --- | --- | --- |
| 18 | Aryan | Send a quote to a Hot lead: the first follow-up is the next day, then day 2, 4 and 7. To a Cold lead: day 3 and 10, then the call sheet proposes Nurture. A Warm lead keeps day 1, 3, 7 and 15 |
| 19 | Shravan | Settings, Sales: After the quote shows the Hot, Warm and Cold days; Location shows the far-away warning distance (60 km). Change one and save |
| 20 | Aryan | On a lead, Make a quote task, The office: a note, the budget, Urgent, who sends the finished quote; it lands on Shravan's Quote desk with its due time |
| 21 | Aryan | End the meeting: The office makes it has Urgent and who sends; the bill and the connection facts sit on the page with Edit and the bill photo |
| 22 | Aryan | A lead with a location: the visit card says Leave by on the call before leaving and once confirmed; My Day's visit row has a Maps button |
| 23 | Aryan | After a visit closed as Customer not there, a Connected call: the first pick reads Book the visit again |
| 24 | Aryan | End a meeting with "The customer did not allow photos": Progress says "no photos, customer did not allow", and the quote after it says "Estimate, roof not seen" |
| 25 | Anjali | Add a lead: Location, Paste, with a WhatsApp link copied; the lead opens with its location. In the first call form the Home block has the Location line |
| 26 | Anjali (phone) | With no lead opened since Arka started, share a location from Google Maps to Arka: it asks whose location it is |
| 27 | Saurav | A technical survey task has Open in Maps |
| 28 | Aryan | Pictures: Leads with nothing due says All calls done for today with the house; My Day with nothing left; the loan pre-check result has its mark; waiting at the door shows the clock |
| 29 | Aryan | Booking amount received: after saving, the Won moment (the trophy, Booked, the amount and the job), with Open the job and Back to Leads |
| 30 | Aryan (phone) | Home: Good morning with the sun, the counts (calls, visits, quotes to make, late), the next visit with its steps and its button, Today with See all |
| 31 | Anjali (phone) | Leads: the count line under the title, the views in one row that scrolls, Up next with Call and WhatsApp, rows in two lines with how they pay on the right |
| 32 | Any (phone) | More: one-line rows in Work, Team and Settings; the first row opens the profile with the photo, the month's numbers and Change password |

Not in this build, because they need the WhatsApp updates number and Meta's verification: the customer's
code at the visit (the meeting starts with a photo and shows Not verified until then), the messages Arka
would send itself (the reminder the evening before, running late, after no answer), the location arriving
by itself, and on Jobs the customer updates and the tracking page. The quote's price list waits for Bharat's
prices (the price is typed by hand until then).

## Build 17: what to test (the quote maker; 26 Nov 2026)

Requests R52 to R55; the solution is `docs/leads-visits-quotes.md`, sections 18 to 20; the contract is
`docs/build-17.md`. Install the new "Latest test build", released 26 Nov at 8:12 pm; the app calls it "Build 19" ("Build 18",
7:41 pm, drew page 1 of the PDF without its kW line and chips) (Arka offers it on opening; on the PC unzip it as
before). Same logins as Build 16. On-grid and hybrid only; the
price is typed.

| # | As | Check |
| --- | --- | --- |
| 1 | Shravan (PC) | Roles and Settings, Quote Maker, Products: the categories with their counts; Solar panels shows Waaree as the default make with its models (cells, DCR, warranty years) and the Offered switch; switch one model off and on. Add a make, Add a model. Paste a list with two lines ("Adani 545 W Mono PERC DCR", "Deye 6 kW hybrid single phase"): the table to check, then Add 2 |
| 2 | Shravan (phone) | More, Roles and Settings, Quote Maker: the seven pages. Quote numbers: this year's files start at STG/Q/26-27/0101; set the next number above Quote Maker's last number of this year and Save: the next new customer's file starts there |
| 3 | Shravan | Quote Maker, WhatsApp message: the four texts (the first quote, a changed quote Rev 2, another option, the same quote again) with Put in a blank; change one, Save |
| 4 | Aryan (phone) | A lead with a bill, Make the quote: the size that fits the bill is picked and its kit fills every part, written as the PDF's table; tap Solar panels (makes, then models; how many is worked out); the inverter says Auto; Off-grid shows Being built |
| 5 | Aryan | Type the price: he pays, the subsidy (₹78,000 and ₹30,000 from 3 kW, only with DCR panels), the net cost, the payment in 35, 50 and 15; the check line says Ready for the PDF. Leave and come back: the draft saved itself |
| 6 | Aryan | Preview: Short (3 pages) and Full (5 pages); the file name ("ST Green Quote 0124, ..."); the message is the first quote's text with the name and your number; Send on WhatsApp opens WhatsApp Business with the PDF and the message; back in Arka, Yes, sent: the stage is Quote sent and the follow-ups start |
| 7 | Aryan | The lead's Quotes: option A with the file's number, Sent; Add an option, Hybrid with a battery: option B (0124-B) with the battery; send B: the message is the "one more option" text |
| 8 | Aryan | Change A after it went (the structure HDG to ZAM, the price): sending makes Rev 2 and its message says what changed. Send a quote again with nothing changed: the "here it is again" text. Short or Full alone does not make a new revision |
| 9 | Aryan | Finish later: I finish it (by 7 pm today before 5 pm, else 12 pm tomorrow, or Pick a time) puts the task in My Day; The office makes it (24 hours, or 6 or 2 office hours as urgent, a note, who sends) lands on Shravan's Quote desk with its due time |
| 10 | Aryan | End the meeting, The quote: I finish it later shows Today by 7 pm, Tomorrow by 12 pm and Pick a time; The office makes it shows 24, 6 and 2 hours with their times |
| 11 | Shravan | The Quote desk: a request from 9 or 10 has Make the quote, which opens the customer's quote file. Booking amount received on option B: option A closes as Not chosen |
| 12 | Gaurav (PC) | A lead's Quotes: the options as tabs, the builder, the PDF beside it changing as you change a part (a moment after). Send on WhatsApp: the PDF is saved in Documents, Arka Quotes and shown in its folder, the message is copied and the chat opens; drop the PDF, paste, Enter; then Yes, sent |
| 13 | Aryan | A part not in the list: Not in our list, type it. Shravan sees it in Quote Maker, Products, Typed in quotes: Add to our list, Same as (a model), or Leave |
| 14 | Aryan (phone) | No network while making a quote: the note says it is kept on the phone; with the network back it saves by itself (also after closing and opening the quote again) |

Not in this build: prices by product and kit prices (the price is typed); sending by itself through the
WhatsApp API; off-grid; on the PC, the builder's two-column layout, Compare A and B and the page pictures beside
the live PDF (see `docs/build-17.md`).

## Build 18: what to test (the follow-up rules, the look, the quote list; 29 Nov 2026)

Request R68; the solution is `docs/leads-visits-quotes.md`, sections 21 and 22; the contract is `docs/build-18.md`.
Install the new "Latest test build" (released 29 Nov; the app calls it "Build 20"): open the old app first and
check that Arka offers the update by itself (the check he asked for). Same logins as Build 17.

| # | As | Check |
| --- | --- | --- |
| 1 | Anyone (phone with the three buttons) | The tab bar: every label shows whole; Jobs shows the file folder, Home the house |
| 2 | Anyone (phone) | The app icon on the home screen: a white letter A on green, no sun, no white box; with themed icons on, a one colour A |
| 3 | Shravan | Quote Maker, Products: panels only Waaree 585, 605, 615 W DCR, Adani 620 W DCR and 630 W non-DCR, Reliance 710 W non-DCR, Premier Energies 600 and 620 W DCR; inverters only Deye (on-grid and hybrid, from his lists) and Havells 2 to 5 kW; Deye on-grid 10 years up to 10 kW; ZAM 25 years |
| 4 | Shravan (PC), Aryan (phone) | Quotes page (PC) or Quote desk (phone): New quote, pick an open lead or A new customer: the quote file opens on a new option |
| 5 | Aryan | A quote with non-DCR panels (no subsidy): the PDF's steps page says Paperwork (the net meter application), and the full quote ticks Net meter application, not PM Surya Ghar |
| 6 | Aryan | A lead's next action, Change: the three ways (The customer asked, My day is full, Waiting on our side) with the line under each. My day is full to tomorrow: saved. Again: "moves a follow-up once". My day is full to next week: too far |
| 7 | Aryan | The customer asked, on a lead with no talk today: refused ("log the talk first"). After a Connected call: saved, up to 30 days; 40 days: Nurture instead |
| 8 | Aryan | Waiting on our side on a lead with an open quote request: My Day says "Waiting on our side" and it is not late; when the quote is ready it comes back, due now |
| 9 | Aryan | Log a call by hand (not from the call log) as No answer: the sheet says it is kept as a note and asks no next action; the follow-up stays where it was |
| 10 | Aryan | A Connected call: eight picks. Ready to book: pick a day within 3 days; Collect the booking shows on My Day with no Done; Won closes it. Thinking it over: asks the day they decide. Comparing: a call tomorrow. Waiting on family or money: a call in 2 days, and the lead shows the risk |
| 11 | Aryan | Close a lead nobody spoke to this week with "The price is above their budget": refused; with a Connected call first: closes |
| 12 | Aryan, Anjali | A follow-up moved with My day is full: once its new day passes, My Day and Needs attention say "Late since" its first day |
| 13 | Anjali | A follow-up of Aryan's 2 working days past its due day: within the hour a rescue call (a help request) is on her My Day, and Aryan is told |
| 14 | Anjali | Monday from 10:07 am: Spot checks on My Day (Aryan's and Gaurav's Connected calls or visits). Open one: Call, then Not happy with a few words: Shravan gets a notification, the lead shows the line; Aryan does not see the checks |
| 15 | Shravan | Scorecard (the sidebar on the PC; More on the phone): one row a person: done on time, moved by us, late now, typed calls, first call, visits met, closed, spot checks; Last 7 days and The week before |
| 16 | Shravan | Roles and Settings, Sales, Follow-up rules: the seven numbers; change one, Save |

Not in this build: Share to Arka for WhatsApp chats, the phones' call log health, a backup for the Quote desk
(Build 19); the photos of the papers with Collect the booking (they go into the job's documents; Jobs are on hold);
the new logo on the quote PDF (waits for which logo); prices by product.

## Build 19: what to test (the next action, Hand back, less on the screens, the update; 29 Nov 2026)

Request R72; the solution is `docs/leads-visits-quotes.md`, sections 23 and 24; the contract is `docs/build-19.md`.
Install "Latest test build" (the app calls it "Build 21"). The demo data is new: reload it first with the workflow
"Load demo data (test database only)", so the dates are fresh. Same logins as Build 18.

| # | As | Check |
| --- | --- | --- |
| 1 | Anyone | The update: once his steps A (the signing key) and B (the update token) are done, an older Arka offers Build 21 by itself and installs over the old one. Until then, uninstall and install by hand once |
| 2 | Aryan (phone) | Leads: every name whole, the rating as its picture only, on the right "11:00", "Tomorrow" or "2d late"; under it the next step in a few words ("First call", "Follow-up 2 of 4"); no pay way, no last note |
| 3 | Aryan | My Day: chips that scroll sideways ("All 14", "Calls 9"); the card says "14 to do · 3 late"; rows titled with the customer, late in a word ("3d late") |
| 4 | Aryan | A lead page: the card says "Call Geeta", the step under it, no "Aryan's", no "given by"; two buttons, Call now and Can't today |
| 5 | Aryan | Can't today on a lead with no talk today: The customer asked shows Call first (it dials); My day is full moves to tomorrow once (again: "used once"); Waiting on our side only with a quote or a check open; Hand back to Anjali |
| 6 | Aryan | After a Connected call (over 20 seconds), Can't today, The customer asked: pick a day up to 30 days: saved, the customer's day |
| 7 | Aryan | A call from Arka shorter than 20 seconds: the outcome sheet has no Connected; it says it is a try |
| 8 | Aryan | The outcome sheet after a Connected call: the eight picks set the next step; no Change link (Shravan still has it) |
| 9 | Aryan | Log a site visit by hand with a later day: refused ("log the talk first"); an office visit by hand when not checked in at the office: refused; checked in at the office: saved |
| 10 | Aryan | A typed WhatsApp call, Connected: the customer's day is saved; then Nurture or Lost with the price reason: refused until a call from the call log or a met visit |
| 11 | Aryan | Hand back (Can't today, or the lead's More): pick Can't reach them, Take it: the lead leaves your list and is on Anjali's day with the reason. Another lead, Try once: it stays yours; Anjali gets one round of calls |
| 12 | Anjali | My Day: the Try once on top (Kavita Verma), Prakash Chandra Sharma handed back by Gaurav with the reason |
| 13 | Anjali | Needs attention: Late with the team on top (Geeta Devi Sharma, Dinesh Yadav), each with Take back and Remind. Take back: the lead is hers with a call within the hour. Remind: the owner gets it |
| 14 | Anjali | No rescue help requests any more; the 8 of Build 20 are closed. From tomorrow 10:13 am, one notice a day when follow-ups turn 2 working days late |
| 15 | Gaurav | Ashok Kumar Rathore: Collect the booking tomorrow 5 pm, no Done tick; Harish Chandra Pandey shows Waiting on family or money |
| 16 | Shravan | Scorecard: the Handed back column; the CEO's name reads Shravan everywhere |

Not in this build: Share to Arka for WhatsApp chats, the phones' call log health, a backup for the Quote desk; the
WhatsApp playbook on each step; the no-answer strip with Undo; hiding the Jobs sample tasks from My Day (his
answer); the new logo on the quote PDF (which logo).

## The design link: what to test in Arka (request R96; 25 Dec 2026)

Needs SuryaX 6.20 on the phone and the design page on Cloudflare. Only with your own number on the lead: links on the
test database are for testing.

| # | As | Do | Expect |
| --- | --- | --- | --- |
| 1 | The lead's executive | SuryaX, a plan on the lead: Share, Design link, Send. Open the link on another phone | A notice "Design opened" on his phone; a tap opens the lead. The lead's log: Design link made, sent, opened by the customer |
| 2 | On the other phone | Approve the design with a name | A notice "Design approved"; the line in the lead's log with the name |
| 3 | On the other phone, another link | Request a change | A notice "Change requested" with the words; the log has them as a note |

## Roof design and the Project Coordinator: what to test (requests R94 and R95; 7 Dec 2026)

Needs SuryaX 6.1 on the phone (the Releases page of the `suryax` repository) beside this build of Arka.

| # | As | Do | Expect |
| --- | --- | --- | --- |
| 1 | Shravan | People | Rajkumar is there with the role Project Coordinator; no Saurav. On his page, Use SuryaX is on |
| 2 | Shravan | People, Rajkumar: set his phone number, then Make a login | Arka shows the password once. It stays his password until you set a new one. No screen asks him to choose another |
| 3 | Any employee | More, and the profile | No Change password. Shravan has it |
| 4 | Gaurav or Anjali | A lead, Technical survey: ask for tomorrow | It goes to Rajkumar: his task, his push |
| 5 | Rajkumar | Open the survey from his day | A Roof design row with the button New plan. It opens SuryaX on a new plan for that lead: name, phone, address filled in |
| 6 | Rajkumar | In SuryaX: Start, place the panels, go back to the list | The plan syncs by itself. In Arka the lead's Details tab shows Roof design first: kWp, panels, who and when |
| 7 | Rajkumar | In SuryaX: Share, Design PDF, Share PDF | With the Drive connection made: the row in Arka says Design PDF. A tap opens the PDF in Arka, with Share. Without the connection: SuryaX, the plan's menu, Linked lead, says Google Drive is not connected |
| 8 | The lead's executive | The lead's Details, the SuryaX button | SuryaX opens that plan (he needs Use SuryaX). On Windows there is no button, the PDF still opens |
| 9 | A person with no access to the lead | | Sees neither the lead nor its roof design |

## Build 20: what to test (after the visit, leave, the lead code, the simple quote, live location; 2 Dec 2026)

Request R90; the contract is `docs/build-20.md`; the specs are notes 101 to 151 above, section 25 of
`docs/leads-visits-quotes.md` and `docs/attendance-leave-and-live.md`. Install "Latest test build" (the app calls
it "Build 24") by hand over the old app: it carries the ST Green key, as Build 22 did, so it installs over it and
keeps the sign-in. Arka offers an update by itself only after his step B, the token `RELEASES_TOKEN`
(`docs/ACCOUNTS.md`, 6b). The demo data was loaded again on 2 Dec at 3:41 am, so its days count from Wednesday
2 Dec; on a later day, run "Load demo data (test database only)" first. Same logins as Build 16. Try WhatsApp only
on a lead with your own number: the demo's numbers are made up and may be someone's.

| # | As | Check |
| --- | --- | --- |
| 1 | Aryan (phone, at the office) | Check in at the office: it counts as the office (the pin at HIG/B-175 Shastripuram, 100 m around it). More than 100 m away it says Away with the distance and waits for approval |
| 2 | Aryan (phone) | A quote, Send on WhatsApp: the customer's chat opens in WhatsApp Business (or WhatsApp) with the PDF attached and the message as its caption, also when his number is not saved in the phone. Tap Send there, then Yes, sent in Arka |
| 3 | Gaurav (PC) | Send on WhatsApp: the chat opens with the message typed in and the PDF on the clipboard; Ctrl+V attaches it, then Enter |
| 4 | Anjali | My Day: the day's calls and visits first; the spot checks, when there are any, are one row after them that opens their list |
| 5 | Anyone (PC) | The hand pointer on every button, row, chip and tab |
| 6 | Aryan | A quote file with two options: Remove option B (never sent): it leaves the file. A sent option has Withdraw option A instead: pick why; it closes and stays on record |
| 7 | Anjali | Every lead has a code: the line under the name on the lead page starts with it (AG and a number). Leads search: the number alone (for AG1042, type 1042) finds the lead. Shravan: Settings, Sales, Lead code says AG and a running number |
| 8 | Anjali | My Day: Visit feedback for Pooja Mittal (Aryan's meeting today). Open, Call; the result is four tiles: Went well, Has a concern, Did not happen, No answer. Pick Has a concern, Price, her words in one line, Save: Aryan sees "To the office: Price" on her lead under his own view, and his next call is due by the next working day |
| 9 | Gaurav | Manoj Tiwari's lead: his own view and "To the office: Price: Says ZAM costs more than the quote he has" on the first card; the brief's two lines under the code line. With no Connected talk for 2 working days the concern shows on Shravan's Needs attention |
| 10 | Aryan, Anjali | End the meeting of a new visit without a booking: Anjali gets its Visit feedback (same day before 4 pm, else next working day by 1 pm). No answer: it comes back in 2 office hours. Did not happen: Shravan's Needs attention shows the visit as Disputed with It happened and Not done |
| 11 | Aryan | Can't today on a lead: Ask for a cover call (in place of Hand back): why and by when, Ask. The lead stays yours; Anjali's My Day has it under Cover calls for Aryan, and what she gets comes back to you |
| 12 | Anjali | My Day: Cover calls for Aryan with Kavita Verma. A follow-up 2 working days late becomes a cover call by itself; the lead never changes hands |
| 13 | Gaurav | A lead's More, Give up the lead: pick why, Give up: "Given up. (The first name) is with the office now"; the lead is Anjali's, to keep or give, as Prakash Chandra Sharma is in the demo |
| 14 | Gaurav | Call Manoj Tiwari after Anjali had a Connected call with him today: Arka first says "Anjali spoke to Manoj at" the time, with Call anyway |
| 15 | Shravan | Scorecard: the columns Not done, Given up and Cover calls. Settings, Sales, After the visit: Visit feedback, Feedback: no answer, A concern still open, Cover calls |
| 16 | Saurav | More, Leave: Waiting, with Friday's date (the demo's day off). Ask for leave: the days, Full day or a half, why (Sick, Personal, Family, Out of town), a note: it waits for an approver |
| 17 | Shravan | Attendance, Leave: Saurav's request with Approve and Decline. Approve lists the visits booked on those days, each to open and move or give. Nobody decides their own leave |
| 18 | Shravan | Put on leave: Gaurav for tomorrow. His name says On leave wherever a person is picked (Give to, Book a visit), with one warning before it is picked anyway; Pankaj says On leave next Monday and Tuesday. On the leave's first morning his due follow-ups go to Anjali as cover calls |
| 19 | Aryan | A new quote for Pooja Mittal (a home, with the subsidy), Preview: Short is two pages. Page 1: the new logo, her name and place, the kW with On-grid and Residential, the 3D home, What we install as one table with the make first on every row, then the warranty and the price side by side (You pay us, the subsidy, the net cost after the subsidy on gold). Page 2: the six steps, how you pay as three tiles, Ready to book with Aryan and his number, the terms |
| 20 | Aryan | The quote form, The PDF: front page Price in the table: the price is the table's last line and the warranty one line. The pages: change their order or switch one off. Full still makes five pages |
| 21 | Aryan | Residential or Commercial, Commercial: no subsidy anywhere, the price as one figure on gold, no 3D home. A lead whose bill says commercial starts there |
| 22 | Aryan | Contact on the quote: the lead's executive by default, or the office number, or anyone who works leads; Ready to book shows the one picked |
| 23 | Aryan, Shravan | ACDB & DCDB takes one make (Havells by default, or Waaree); the cables take AC metres and DC metres; earthing GI or copper bonded, 1, 2 or 3 m; the structure JSW, ZAM 25 years, hot dip 15. Shravan: Quote Maker, Products, a make: Make it the default make; Quote Maker, PDF: the default front page and the pages |
| 24 | Anyone (phone) | A narrow phone, or a bigger font (the phone's Settings, Display, Font size): every tab, label and chip whole, nothing cut |
| 25 | Aryan, Gaurav (office phones) | The setup, once a phone: install, sign in, check in. "Location on this office phone" says why; Android asks for the location (choose Allow all the time), notices and no battery limit for Arka. On Xiaomi, Redmi, Poco, Oppo, Vivo and Realme also Autostart on and Arka locked in the recent apps. The notice "Arka is sharing this office phone's location" stays on the phone |
| 26 | Shravan | Settings, Location: Live location (off), A position every 10 min, Office phones with each tracked person Ready or Fix; Fix lists what that phone still lacks |
| 27 | Aryan (office phone) | Swipe Arka away from the recent apps: the notice stays. Restart the phone and do not open Arka: the notice is back a minute or two after unlocking. At the next build, the update brings it back by itself too |
| 28 | Anjali | More, Last seen, List or Map: each checked-in office phone's last position, never older than 10 minutes; Silent after 20 minutes without one. Tap a person: the day's dotted trail, its stops, Other days. After check-out: Checked out at the day's last place. No live |
| 29 | Shravan | Switch Live location on. Last seen opens on the Map: the office phones' pins, Live on those that answer within seconds; walk with one: its pin moves every few seconds. Tap it: the speed, battery, accuracy and since when, Open in Maps. After check-out the phones stay on his map. A fake GPS app shows Fake GPS |
| 30 | Shravan | Turn the location off on one phone: within 20 minutes in office hours his map says Silent since, location off, with one notice (one a phone a day). A Force stop of Arka shows Silent with no reason |
| 31 | Shravan | A phone that is not ready (location only while open, or the battery restricted) still checks in; he gets one notice a day naming what it lacks |
| 32 | Shravan (PC) | Last seen: the list and the person's card on the left, the map on the right |

Rely on live location only after two working days on the real office phones: each make, a swipe, a restart and an
update (`docs/attendance-leave-and-live.md`, section 3).

Not in this build: page 3 of the quote (it waits for his points and photos); whether the app's green moves to the
quote's forest green (note 123); Google Maps location sharing (not app work); the pair model and rows 1 to 3 of
section 22; Arka 2. Off-grid stays greyed with "Being built" in the quote form.
