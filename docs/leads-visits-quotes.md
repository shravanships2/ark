# Arka: leads, visits, quotes and the technical survey (the solution)

The answer to request R25 of 24 Nov 2026, approved and locked by Bharat the same day (request R26). No
code is written yet: the leads are built first (Step 1), then the quotes and the technical survey (Step 2).

- Status: **Sections 1 to 15 are approved and locked.** Sections 1 to 10 on 24 Nov 2026, 3:58 pm (request R26),
  with the defaults of section 10. Sections 11 to 14 on 24 Nov, 4:23 pm (request R28): "yes to all".
  Section 15 on 24 Nov, 4:41 pm (request R31). Anything new after this is proposed first, in a few lines
  with the reason, and built only after his yes.
- Sections 16 (the site's location, with its four defaults) and 17 (the update prompt), and WhatsApp's own
  icon in section 14, came with request R35 on 25 Nov and were **approved and locked on 25 Nov, 12:26 pm
  (request R36): "yes to all".** They are built in Step 1. No code until he says so.
- Master copy: `docs/leads-visits-quotes.md` in the repository `shravanships2/ark`. The claude.ai project
  holds the same text as `claude/arka-leads-visits-quotes.md`.
- Section 18 (the requirement and the quote PDF: Quote Maker inside Arka) is **proposed, not approved**
  (request R43, 26 Nov, 10:34 am). It waits for his yes. No code. The look of the PDF was drawn first, as he
  asked at 11:27 am (request R44, note 76): `design/new-look/quote/`; it waits for his word. What ST Green
  fits (the inverter, the structure, the cables) is in section 18, Part 3, as he set it at 12:40 pm (request
  R46, note 78). The warranty of each part is filled in the quote form (request R47, note 79). Every headline,
  make, size and warranty year on the PDF is a quote setting (request R48, note 80). The short quote writes
  each part as a bold line with its detail under it, and its last page is four things (request R49, note 81).
- Section 19 (the quote module: the product list with brands and models, the dropdowns, the PDF that every
  quote makes, short by default, and sending on WhatsApp) is **proposed, not approved** (request R50,
  26 Nov, 3:21 pm, note 82). It adds to section 18 and waits for his yes. No code. What Quote Maker v2.11 has
  was read from its source the same day (request R51); the source is kept in `reference/quote-maker/`.
- Section 20 (making a quote: the flow on one screen, the customer's quote file with options and revisions,
  the quote number, the product list fed day by day, the phone and the PC) is **a first draft, not approved**
  (request R52, 26 Nov, 4:12 pm, note 83). Its nine screens are in `design/new-look/quotemaker/`. It waits
  for his word. No code. Changed by request R53 (26 Nov, 5:02 pm, note 84): one quote screen at a visit or not,
  who makes the quote with its due time, no part left to the office, and off-grid switched off until it is built.
- The requirements as he gave them are notes 50 to 60 in `docs/testing-notes.md`; later ones are named
  in their sections (R35 is notes 72 to 74, R43 is note 75).
- Jobs are on hold since 24 Nov and are not part of this (see `docs/PLAN.md`, section 4).
- Sections 21 (follow-ups that cannot be gamed, request R58) and 22 (gaps found walking the workflow) are
  **proposed, not approved** (written down 28 Nov, 4:39 pm, request R59; notes 85 and 86). No code until his word.
  The project holds them as `claude/arka-follow-ups-and-gaps.md`.
- Sections 23 and 24 were built in Build 19; section 25 (after the visit) is approved, locked and built in
  Build 20. Section 26 (one talk, one entry: the follow-up record, the one Log sheet and the lead page on the
  phone) is **proposed, not approved** (3 Dec, request R93; notes 159 and 160). No code until his word.

## 1. The problems and the answers in one view

| Problem today | Answer | Section |
| --- | --- | --- |
| The lead score is a count of dots with six words, and a separate hot, warm or cold pick after the visit. It does not say why a lead is hot | One rating, Hot, Warm or Cold, from three plain questions, with its reasons shown | 2 |
| Stages run in one line, so a quote sent before the visit makes the lead look as if the visit was done | Progress: the facts side by side, each with its own state, date and person | 3 |
| Nothing shows that an executive has left for a lead, reached, is in the meeting, or was sent back | The visit runs in clear steps: confirm, on the way, reached, meeting, result | 4 |
| A visit can be logged without a real meeting | The meeting starts with the customer's code, sent to the customer on WhatsApp, and the place | 5 |
| At the site the executive can only note things | In the meeting: the requirement, then the quote now, later, or a quote request to the office | 6 |
| Quote work sent to the office has no owner | The Quote desk: every request lands with Shravan, who makes it or gives it to anyone who makes quotes | 7 |
| The technical check is a small side task | The technical survey: a request to the technician, in his tasks, with the visit steps and a guided form | 8 |
| The first call is logged like any other call, so what the rating, the loan and the quote need is asked late or never | The first call form: four short blocks filled by taps while she talks, with a loan pre-check | 12 |
| Lost has a typed reason, so nobody can count why leads are lost | Closing with a reason picked from groups; the reason files the lead as Lost, Nurture or Disqualified | 13 |

Words used from here on: **Lead rating** (Hot, Warm, Cold), **Progress**, **Site visit** (the executive
meets the customer at the site), **Technical survey** (the technician measures the site), **Confirmation
call**, **Customer's code**, **Quote request**, **Quote desk**, **Price list**. They go into the glossary
when Step 1 starts.

## 2. Lead rating: Hot, Warm, Cold

**Today (Build 15).** The lead score adds one dot for each good sign (own house, a bill of ₹2,500 or more,
decides within 30 days, answered the last call, a referral, a feasible roof) and takes one for each bad
sign, from 0 to 5, shown as six words from Very strong to Cold. A lead can look Strong only because of
the house and the bill, with no sign that the customer will buy soon.

**New: three questions, one rating.**

| Question | Answered from |
| --- | --- |
| Fit: can this customer buy from us? | Own house or the right to use the roof; a bill of ₹2,500 a month or more; the roof, once seen |
| Timing: when will they decide? | The day the customer named ("this month", "after Diwali") |
| Contact: are they talking to us? | The last real conversation (a Connected call, a WhatsApp reply, a meeting) and the unanswered tries |

The rule, checked in this order:

1. **Not a fit** (grey): a rented house or no right to the roof, a roof that is not feasible, or marked
   Disqualified.
2. **New**: no conversation yet. No rating is shown; the first call rules decide the order, as today.
3. **Cold**: decides after 60 days or is only asking; or 3 tries in a row with no answer; or no
   conversation for 21 days.
4. **Hot**: the fit is confirmed, there was a conversation in the last 7 days, and there is at least one
   buying sign: decides within 15 days; asked for the visit or the quote; a visit is booked or done; said
   "ready to book" at the meeting.
5. **Warm**: everything else. Interested, but one of the three is still missing.

- **Risks are shown, not counted.** Price too high, comparing vendors, a loan with no pre-check, the
  decision maker was not there, the visit moved 2 times. A Hot lead with a risk stays Hot and shows the
  risk under it.
- **It moves by itself** after every action and every night. A Hot lead nobody spoke to for 7 days turns
  Warm; a Warm one turns Cold after 21 days. A Cold lead that answers and names a day turns Warm or Hot.
- **Nobody types the rating.** The one input from a person: at the end of a meeting the executive picks
  how ready the customer is (Ready to book, Needs time, Not now). It replaces today's hot, warm or cold
  pick after the visit.
- **The lead page says why**: "Hot: own house, bill ₹4,200, decides by 30 Nov, spoke yesterday. Risk:
  comparing 3 vendors." When the fit is not confirmed it names what to ask.

What the rating changes:

| | Hot | Warm | Cold |
| --- | --- | --- | --- |
| Order inside each queue group | First | Second | Last |
| Follow-ups after a quote, in days | 1, 2, 4, 7 | 1, 3, 7, 15 (as today) | 3, 10, then Nurture |
| Needs attention | No touch for 1 working day | As today | As today |

The numbers (2,500, 15, 60, 7, 21, 3 and the follow-up days) sit in Settings, Sales. On screen the rating
is its word with a small three-bar mark in ink. It gets no colour of its own: red, amber and blue keep
their meanings (late, on the customer, an office over its time).

## 3. Progress in place of the stage line

**Today.** A lead has one stage out of six (New, Contacted, Survey booked, Survey done, Quote sent, Won).
It never goes back and it is drawn as one line, so every step before the current one looks done. When a
quote goes out before the visit, the line shows the visit as passed.

**New.** The lead page shows a **Progress** card. Each line stands alone:

| Line | States | Example |
| --- | --- | --- |
| Contact | Not reached (with the tries); Connected (date, who) | Connected 28 Oct, Anjali |
| Site visit | Not booked; Booked (Tentative or Confirmed); On the way; In the meeting; Done (date, minutes, Verified or Not verified); Customer was not there; Not needed | Booked Sat 7 Nov, 11:00, Aryan |
| Technical survey (only when one is asked) | Asked; Booked; Done (its result); Could not survey | Done 3 Nov: feasible with changes |
| Quote | Not asked; To make (who, by when); With the Quote desk; Sent (number, amount, valid until) | Sent Q-0118, ₹2,05,000, before the visit |
| Booking | Open; Won (booking amount) | Open |

- A quote sent before the visit says "before the visit" on its line, and the Site visit line still says
  Not booked or Booked. So the question "is the visit done?" has its own answer.
- **The lead's picture** changes with it: a ring of 4 parts (Contact, Site visit, Quote, Booking) around
  the initials. Each part lights up from its own fact, in any order.
- **Rows and pipeline cards** name a missing visit in words when the quote went first: "Quote sent, visit
  not done".
- **The stage stays in the database** for the pipeline columns and the reports, where it means only "the
  furthest point reached". Its words change so that Survey means one thing: Visit booked and Visit done
  for the executive's visit, Technical survey for the technician's.

## 4. The site visit, step by step

| Step | What the executive does | What Arka does |
| --- | --- | --- |
| Booked | Nothing new. Anjali or the executive books the day and time, Tentative or Confirmed, as today | The visit sits on the executive's day. The evening before, the customer gets a reminder on WhatsApp (a saved message that Anjali sends, until the WhatsApp number is connected) |
| Confirm | Calls the customer before leaving | Reminds him 60 minutes before the visit (Settings). When the site's pin is known it shows "Leave by 10:20", worked out from the distance. After the call one tap: Confirmed, leaving now; Asked for another time; No answer |
| On the way | Taps Start the trip | Saves the time and the place. The team sees "Aryan: on the way to Ritu Agrawal since 10:20". One trip at a time. If the next visit will be late Arka offers "Tell the customer I am late" |
| Reached | Taps I have reached | Checks the place against the site's pin (within 200 m). With no pin yet, this place becomes the pin |
| Meeting | Asks the customer for the code and types it (section 5) | Starts the meeting clock. The visit is Verified |
| Result | Ends the meeting with its result (section 6) | Updates Progress, the rating and the next action |

When it does not go to plan:

| What happens | The executive taps | What Arka does |
| --- | --- | --- |
| No answer before leaving | No answer | A second try 10 minutes later, as today, and a WhatsApp to the customer. Still nothing: he picks Go anyway, or Not reachable. Not reachable sends the visit back as To rebook, with a call for the lead's owner today, and counts a try |
| The customer wants another time (on the call, at the door, or later) | Another time | The new day and time, and who moved it. "Moved by the customer" and "Moved by us" are counted apart. 2 moves by the customer show as a risk on the lead |
| Reached, but nobody is home or answers | Customer not here | A wait clock of 15 minutes (Settings) with Call and WhatsApp. Then Customer came (go on), or Leave: the visit closes as "Customer was not there", proved by the place and the time, with a rebook call today |
| The executive runs late or cannot go | Running late, or Cannot go | Late: the customer gets the new time. Cannot go: the visit goes to another executive or moves, with the reason, as Moved by us |
| The customer calls back later by himself | Nothing | As today the call log matches the number: a missed call gives a Call back task and a push; an answered call asks for its outcome. New: when a visit was missed, the outcome sheet offers Book the visit again |
| The meeting was never ended | Nothing | After 2 hours Arka asks "Still in the meeting?". At 8:30 pm an open meeting closes as "No result given" and shows in Needs attention |

Location is read only at the taps (Start the trip, I have reached), and the steps work without network,
except the code.

## 5. The customer's code

- **How it works.** At "I have reached" Arka sends a 4-digit code to the customer's WhatsApp. The
  customer reads it out, the executive types it, the meeting starts. The executive never sees the code in
  Arka. A code lasts 10 minutes, can be sent 3 times and tried 5 times.
- **What it proves.** The code proves the customer took part. The place proves where it happened. Both
  together make the visit Verified.
- **When the customer cannot give a code.** The executive taps No code, picks why (no WhatsApp on this
  number, the phone is not with them, the message did not arrive, the customer does not want to, no
  network here) and takes a photo at the site. The meeting starts, marked Not verified. The CEO sees every
  Not verified visit in one list.
- **The number.** The code goes to the lead's WhatsApp number. It can be corrected at the door; a number
  changed at the door shows on the visit.
- **What it needs.** WhatsApp only allows codes through its Business Platform, as an "authentication"
  message with a fixed text ("1234 is your verification code"). That needs the WhatsApp updates number
  and a Meta business portfolio that Meta has verified; both have been waiting on Bharat since 22 Oct.
- **Cost.** Meta's price for a code in India is about ₹0.12 for each delivered message, plus GST (checked
  on 24 Nov 2026). 200 visits a month are about ₹25.
- **Until the number is ready.** Meetings start with the place and a photo. The code is one switch in
  Settings and needs no new build.
- **Technical surveys.** The code is off for them by default (Settings): the place and the photos prove
  the survey.

## 6. The meeting

While the clock runs, one screen holds what a first visit needs:

- the requirement (as today: size, kit, payment way, one line for each option the customer wants);
- the bill photo and the connection facts (as today);
- site photos;
- how ready the customer is: Ready to book, Needs time (with the day), Not now.

The meeting ends with one or more results:

| Result | What follows |
| --- | --- |
| Requirement taken | The quote, one of three ways. **Now**: made at the site from the price list (Step 2). **I make it**: the executive's task, due by 7 pm as today. **The office makes it**: a quote request to the Quote desk (section 7) |
| Technical survey needed | A request to the technician (section 8). It never holds up the quote, as today |
| The customer needs time | A follow-up on the day the customer named |
| Booked | Won: the booking amount and the receipt photo, as today |
| Not interested, or not a fit | Lost or Disqualified with its reason, as today |

Changed by request R53 (26 Nov): the requirement is the top half of the quote screen, and **I make it** gets the
due time he picks (today 7 pm by default); the office's due time is 24 hours, or urgent 6 or 2 hours (section 20,
"At a visit or not").

## 7. Quotes: the price list, the quote request and the Quote desk (Step 2)

- **Price list** (Settings, the CEO only). Every item has its cost and its margin. Arka works out the
  list price and the lowest price allowed. Executives see prices, never the cost or the margin.
- **The quote at the site.** The executive picks the size, panels, inverter, structure and extras; Arka
  works out the price. A discount up to the role's limit is free (today ₹2,000 for an executive and
  ₹5,000 for a manager); below that it asks the CEO, who approves in one tap. The PDF is made and sent
  from Arka, by the rules of Quote Maker v2.11.
- **Not in the price list.** The executive writes what the customer wants as a line of his own. Arka
  cannot price it, so the quote becomes a quote request.
- **Quote request.** It carries the requirement, the site facts and photos, the customer's budget, how
  urgent it is, and who sends the finished quote: back to the executive (the default), or sent by the
  maker.
- **Quote desk.** Every request lands with Shravan (Settings: the Quote desk owner), with a push. He
  makes it, or gives it to anyone who holds Make quotes. States: Asked, Being made, Ready, Sent. Asked
  before 4 pm it is due the same day by 7 pm, else by noon the next working day; a late one shows in
  Needs attention. A costing worked out on paper is fine: the maker types the final price and attaches
  the file, as today.
- **Due times, changed 26 Nov (request R53).** A request is due in 24 hours by default (the same time the next
  working day); the executive can mark it urgent, 6 or 2 office hours. This replaces "by 7 pm when asked before
  4 pm, else by noon the next working day" (section 20, "At a visit or not").
- **Where.** On the phone, a Quote desk list for those who make quotes. On Windows, the Quotes page.

Today a quote task can already go to "me", to a person or to an office queue. The queue has no owner, no
due time and no page of its own; that is what this adds. The price list itself (items, costs, margins,
GST, subsidy) is worked out with Bharat at the start of Step 2.

## 8. The technical survey (Step 2)

It grows out of today's technical check (asked from the lead page, answered as feasible or not).

- **Asking.** From the lead page or from the end of a meeting: the site (address and pin), what to check,
  the day wanted, notes and photos.
- **Who.** The person who holds "Does technical surveys" (today Saurav, as the technical check). It
  shows in his tasks, with a push. He sees the address, the contact and the survey, but no history and no
  quotes, as today. He gets no installation tasks.
- **The visit.** The same steps as the site visit: confirm, on the way, reached, result.
- **The guided form.** The roof (type, size, direction, height, parapet); shade and the objects on the
  roof; the structure needed; the places for the inverter and the boards; the cable route and its
  lengths; earthing; the meter and the connection (phase, sanctioned load); access (stairs, the lifting
  path); photos in six groups. Most of its database columns exist already.
- **The result.** Feasible; Feasible with changes (what changes, and the size that fits); Not feasible
  (why); Could not survey (why, and the new time). The executive is told. "With changes" gives him
  Revise the quote, as today.

## 9. The build, in two steps

Each step is one build with one release and its test list. Inside a step the parts are done one after
the other, each saved on GitHub with its checks passing.

| Step | Build | What | Before the code |
| --- | --- | --- | --- |
| 1 Leads | 16 | The new look's shared pieces, and the Leads screens, My Day and More to their approved boards. The lead rating. Progress and the new ring. The visit steps, the meeting and its results, the code behind its switch. Push notifications: a new lead, a missed call, time to leave for a visit. Sections 11 to 14: the visit bar, one row per visit, Ask once, the first call form with the loan pre-check, closing with a reason, the small drawings | Boards for what changes: the Progress card and the ring, the visit steps, the meeting, the first call form on the phone and the tablet, the close sheet. Bharat's yes on them |
| 2 Quotes and the technical survey | 17 | The price list, the quote at the site, the quote request and the Quote desk. The technical survey: the request, the technician's tasks, the visit steps, the guided form. The Windows pages Quotes and Visits | The price list worked out with Bharat. Boards for the quote and the survey form |
| After | | Inventory and attendance. Bharat gives the requirements | |
| On hold | | Jobs, as they are in Build 15 | |

Notes for the thread that builds it:

- Old phones keep working: new facts go into new columns and new functions; no existing function changes
  its signature, and `survey_bookings.status` keeps its values.
- Rating: new `leads.rating` and `leads.rating_why`, worked out in `private.lead_refresh`. `dots`,
  `dots_word` and `dots_why` stay filled for Build 15 phones. The settings go beside `crm.dots`.
- Progress: read from what exists (`timeline`, `survey_bookings`, `site_checks`, `quotes`); `lead_list`
  gets the fields the rows need.
- Visit steps: new columns on `survey_bookings` (left at and where, the meeting's start and end, the
  proof, the wait, the two move counts, why it was missed) and new functions (leave, reach, send the
  code, start, wait, end, late). `visit_log` and `survey_record` stay.
- The code: a server function sends it through the WhatsApp Cloud API; the code is stored hashed.
- Step 2: the price list tables; the quote request on top of today's quote task (kind `quote`), with
  `settings.crm` naming the desk owner; the technical survey on top of `site_checks` and `surveys`.

## 10. The decisions (taken 24 Nov with their defaults)

Bharat approved the whole list on 24 Nov, so the defaults hold. Two still need something from him: the
WhatsApp updates number with Meta's verification (6), and the name of the person for technical surveys if
it is not Saurav (8).

| # | Decision | Default |
| --- | --- | --- |
| 1 | The rating's numbers | Hot: decides within 15 days and spoke in the last 7. Cold: decides after 60 days, 3 unanswered tries in a row, or 21 quiet days. Bill of ₹2,500 for the fit |
| 2 | Progress and the 4-part ring in place of the stage line | Yes |
| 3 | When to call before a visit | 60 minutes before, and "Leave by" when the site's pin is known |
| 4 | The wait at the door before leaving | 15 minutes |
| 5 | A meeting without the code | Allowed with a reason and a photo, marked Not verified and shown to the CEO |
| 6 | The WhatsApp updates number and Meta's verification, needed for the code | Bharat starts them now; until they are ready the place and a photo are the proof |
| 7 | The Quote desk | Shravan owns it; the finished quote goes back to the executive to send |
| 8 | Who does technical surveys, and do they need the code | Saurav, as today; no code |
| 9 | Two builds, one for each step, each with its own release and test list | Yes |
| 10 | Jobs on hold: the Jobs screens keep their Build 15 layout and take only the new colours and type that come with the shared pieces | Yes |

## 11. UI additions after the first lock (approved 24 Nov, 4:23 pm)

The ten boards and sections 2 to 10 are locked. The locked boards were checked against this solution.
Three additions are needed for the visit and the rating to work on the phone. Nothing else changes.

| # | Addition | Why it is needed | Where |
| --- | --- | --- | --- |
| A | **The visit bar.** From Start the trip to the end of the meeting, one slim bar stays above the tab bar on every screen. It names the customer and the step ("On the way to Ritu Agrawal, since 10:20") and holds the next button: I have reached, Type the code, End the meeting | During a trip the executive leaves the lead page for the map, a call or another lead. Without the bar he has to find the visit again to go on, and meetings stay open | The phone shell |
| B | **One visit, one row.** In My Day the call before the visit and the visit are one row that moves through its steps and shows "Leave by 10:05" (today they are two rows). In Activity a visit is one line ("Site visit 31 Oct, 42 min, Verified") with its steps folded inside, like the unanswered tries today | The visit steps add up to five events to each visit. Shown one by one they bury the calls and the quotes, and the executive closes two tasks for one visit | My Day, Activity |
| C | **Ask once.** After a Connected call the outcome sheet shows, only while they are missing, up to three one-tap questions: Own house? Monthly bill? Decides when? Since R27 the first Connected call has the first call form (section 12); Ask once is for the calls after it | A lead turns Hot only when the fit and the timing are known. Asked at the call, the rating fills by itself. Asked nowhere, every lead stays Warm | The sheet after a call |

Checked and left as locked: the queue and its Up next card, the call result tiles, Details, Add a lead,
More, the Windows list, the Windows lead page, and the pipeline by stage (its cards say "visit not done"
when the quote went first).

Approved: each is drawn with the Step 1 boards (Part A) and built in Step 1.

## 12. The first call form (approved 24 Nov, requests R27 and R28)

The first real conversation decides everything after it: the rating, the size to quote, whether a loan can
work. Today it is logged like any other call. The first call form is the lead's qualification, filled
while the telecaller talks.

**Phone and tablet.** Anjali talks on the phone and types on a tablet. Arka runs on both with her login
and the two stay in step.

- She taps Call on the tablet: her own phone dials, and the form is already open on the tablet. Or she
  dials from Arka on the phone, and the tablet opens the form by itself.
- On the tablet the form sits beside what is already known: the answers from the website or Meta form,
  the source, the tries so far. On a phone it is one sheet.

**When.** At the first Connected call of a lead, however the lead was made: by hand, from the website
form, or from a Meta form. What the lead came with is filled in already and she only confirms it. The
form saves as she types, so a dropped call loses nothing. After that call it does not come back: later
calls ask only what is still missing (section 11, C).

**What it asks.** Four short blocks, answered by taps. Only the lines marked "must" hold up Save.

| Block | Asked | How | What Arka does with it |
| --- | --- | --- | --- |
| Need | Monthly bill (must) | A number pad, or quick ranges | Suggests the size from the bill ("about 4 kW"), one tap to take it |
| | Size wanted | 2, 3, 4, 5, 6, 8, 10 kW, or typed | Kept for the requirement and the quote |
| | System type | On-grid, Hybrid, Off-grid | On-grid unless she picks another |
| | Phase | Single phase, Three phase | Three phase is offered only from 5 kW |
| | Structure, only if they mention it | Hot-dip galvanised, ZAM (zinc, aluminium and magnesium coated), Pre-galvanised | Folded under "They mentioned", so it adds nothing to a normal call |
| Home | Own house with the right to use the roof (must) | Yes, No | No makes the lead Not a fit and says so at once |
| Money | How they will pay (must) | Own funds, Bank loan, Not decided | Bank loan opens the loan pre-check below |
| Decision | When they will decide (must); who decides | This month, 1 to 3 months, Later; Self, With family | Feeds the rating at once |
| Notes | Anything else, typed | Always in view at the bottom | Shown on the lead's Activity |

**The loan pre-check** opens only for Bank loan. Four taps:

| Asked | Options |
| --- | --- |
| The property papers (registry) | In the applicant's name; In a family member's name; No registry |
| The electricity bill | In the same name as the registry; In another name |
| The applicant's age | Under 55; 55 or more |
| Income tax returns (ITR), asked only when they have no registry (Bharat, R28) | Files ITR; Does not |

Arka says the result in words as soon as the taps are in:

- **Loan looks fine:** the registry and the bill are in one name and the applicant is under 55.
- **Loan possible, with a note:** "55 or more: a co-applicant may be needed"; "Bill in another name: a
  name correction after booking"; "Registry in a family member's name: that person joins as
  co-applicant"; "No registry: the loan goes on the ITR".
- **Loan will not work:** no registry and no ITR. Arka tells her to offer own funds, or a co-applicant
  who has the papers.

These are ST Green's own rules (the age of 55; registry or ITR). They sit in Settings, because banks
differ and the rules may change. The result removes the risk "loan with no pre-check" from the rating and
goes with the lead into the loan job later.

**How the call ends.** As today, one tap: Book the visit; Call back, with the time; Send the details on
WhatsApp; Not now (Nurture); Lost or Disqualified, with its reason (section 13).

**What exists and what is new.** The lead already holds the bill, own house, the phase, the payment way,
the age, who decides and by when. New on the lead: the size wanted, the system type, the structure, the
property papers, the ITR and the pre-check's result. New in the app: the form, the call from the tablet
to her own phone (it uses the push notifications of Step 1), and the tablet layout.

## 13. Closing a lead with a reason (approved 24 Nov, requests R27 and R28)

**Today.** A lead closes as Lost, Disqualified or Nurture. The reason is typed, with the other
installer's name and price when there is one. Typed reasons cannot be counted.

**New.** The person picks what happened. Arka files the lead the right way from the reason, and asks the
one or two facts that reason needs.

| Group | Reason | Closes as | Also asked |
| --- | --- | --- | --- |
| Price | The price is above their budget | Lost | Their budget, if said |
| | Got a lower price from another installer | Lost | The installer and the price |
| Competitor | Bought from another installer | Lost | The installer, the price, and why: price, brand, a known person, faster |
| Timing | The plan is postponed | Nurture | Until when (the call-back date) |
| | House construction or repair comes first | Nurture | Until when |
| Interest | Not interested any more | Lost | |
| | Was only asking | Lost | |
| Finance | The bank did not approve the loan | Lost | The bank |
| | Papers missing for a loan (no registry and no ITR) | Lost | Which paper |
| | Cannot arrange the money now | Nurture | Until when |
| Eligibility | Rented house, or no right to the roof | Disqualified | |
| | A connection problem that cannot be fixed (dues, the name) | Disqualified | Which |
| | The bill is too low to gain from solar | Disqualified | |
| Site | The roof is not feasible (shade, strength, space) | Disqualified | Filled from the survey when there is one |
| | Outside our service area | Disqualified | |
| Contact | Not reachable after every try | Lost, set by Arka as today | |
| | Wrong number, a duplicate or a fake enquiry | Disqualified | |
| Our side | We were late, or we missed the visit | Lost | |
| | We do not offer what they want | Lost | What |
| Other | Typed by the person | The person picks | The words |

- One reason is a must. A note is optional. Other must be typed.
- The reasons sit in Settings: the CEO adds, renames or retires one. A retired reason stays on the old
  leads.
- Installer names are remembered, so the second time the name is a pick.
- "Papers missing for a loan" comes filled when the loan pre-check said the loan will not work.
- With the dashboards later: lost by reason, by source, by executive, and by how far the lead got.

The database already keeps the reason, the installer, the price and the call-back date on the lead; what
is new is the list, the groups and the rule that the reason picks how the lead closes.

## 14. Pictures and emojis, only where they help (approved 24 Nov, requests R27 and R28)

- **Work screens stay quiet.** Lists, forms and sheets keep line icons only, as locked.
- **A small drawing, in one style** (line art in the app's ink and green), at the few places where a
  screen is empty or something just happened:

| Where | What |
| --- | --- |
| An empty list: no calls due, My Day done, no quote requests | A small drawing and one line ("All calls done for today") |
| Won | The won moment, as today |
| The meeting starts with the right code | A small mark with "Verified" |
| The loan pre-check's result | A small mark beside "Loan looks fine" or "Loan will not work" |
| The wait at the door | A small drawing with the clock |

- **The drawings are designed** (24 Nov): five drawings and three marks as SVG files in
  `design/new-look/art/`, with the sheet `Art.png` that shows each one in its place. On the canvas the
  sheet is "The small drawings and marks". One drawing on a screen at most, 120 px on the phone.
- **25 Nov (request R32): the glossy 3D finish.** Bharat asked for the artwork in the 3D, glossy finish
  of the ST Green logo, and made the logo's roof with its solar panel and sun the official app icon. Both
  are drawn: the app icon, and a set of 25 small 3D pictures in the same finish, in
  `design/new-look/art3d/` and on the canvas ("The app icon", "The 3D pictures, proposed").
  **Approved 25 Nov, 11:58 am (request R34): "now the app looks lively".** The set, now 51 pictures,
  replaces the line drawings above, and **every icon in the app comes from it**: the tab bar, the quick
  actions (WhatsApp, Log, Visit, Quote), menus, rows, the timeline, the moments and the empty lists. The
  rating on a lead is a small flame for Hot, sun for Warm and snow ball for Cold beside the word, in place
  of the three-bar mark of section 2. Three things stay plain lines, because a picture cannot do their
  job: arrows (back, next, open), a tick inside a line of text, and the glyph on a filled green button,
  where a picture in colour would not show.
- **WhatsApp's own icon (25 Nov, request R35).** The WhatsApp picture of the set, a green bubble with
  three dots, reads as a text message. Bharat wants the real WhatsApp icon. So the WhatsApp button, and a
  WhatsApp line in the timeline, carry WhatsApp's own icon: the official file from Meta's brand page
  (https://about.meta.com/brand/resources/whatsapp/whatsapp-brand), used as it is. It is not redrawn, not
  given the 3D finish and not recoloured, because Meta allows only its own files, unchanged, and no
  look-alikes. It is the one icon in Arka that does not come from the 3D set. The file comes from Bharat
  (the page asks him to accept Meta's rules before the download) and goes into
  `design/new-look/art3d/brand/`. Until then the boards keep the green bubble as a stand-in.
- **Emojis** stay out of Arka's own screens: they look different on Android and on Windows, so the app
  would not look the same on the phone and the PC. They are used in the WhatsApp messages Arka sends to
  customers, where they read as friendly.

## 15. The requirement and the photos are a must at every meeting (approved and locked 24 Nov, request R31)

Bharat's rule, in his words made plain: at the site the executive must take the requirement and the
photos. Only when the customer does not allow the photos can he pick a reason instead. Then the quote goes
on as in section 6. Two longer versions of this section (R29 and R30) were dropped for this simple one.

| Rule | How it works |
| --- | --- |
| The requirement is a must | End the meeting stays closed until the requirement is saved: the size, the kit, the payment way, one line for each option the customer wants |
| The photos are a must | House front (1), the roof from two corners (2), the meter with the main board (1). The meeting screen shows the count ("Photos 2 of 4") |
| Only Arka's camera | No picking from the gallery. Each photo carries its time and place, so it is taken at the site, in the meeting |
| The one way out | "The customer did not allow photos", with one reason: wants the price first; the roof is locked or cannot be reached; asked us to come another day; other (typed). There is no other reason to skip them |
| What shows after it | Progress says "Site visit: done, no photos, customer did not allow", and a quote from that visit is marked "Estimate, roof not seen". These visits are in the CEO's list with the Not verified ones |
| Then the quote, as before | The executive makes a quote request for the office, takes it as his own task, or makes the quote right there (section 6; the quote at the site comes with the price list in Step 2) |

One case stays outside the rule: a meeting that ends as Lost or Disqualified needs only its reason
(section 13), because there is nothing to quote.

It is built in Step 1, with the visit steps and the meeting (Part F). No task is made for missing photos
and nothing is added to the phone's lists.

Since request R53 (26 Nov) the requirement is the top half of the quote screen (section 20). The rule stays: End
the meeting opens when that half of at least one option, and the photos, are in.

## 16. The site's location: pasted from WhatsApp, opened in Maps (approved and locked 25 Nov, 12:26 pm, request R36)

Customers mostly send their location on WhatsApp. Bharat wants Anjali to put it on the lead beside the
address, and the executive to open it straight in the maps app on his phone. **Approved with the four defaults at the end; built in Step 1.**

**What Build 15 has.** The lead already keeps a pin (`leads.lat`, `leads.lng`). In Details the Address
row has Directions, which opens Maps at the pin, or searches the typed address when there is no pin. But
the pin can be set in one way only: "Set the pin to where I am now", by someone standing at the house. So
before the first visit there is no pin, Directions searches the typed address, and "Leave by" (section 4)
has nothing to work from. What is missing is the way in.

**The answer.** A Location line under the Address, filled by pasting or sharing what the customer sent.

| Piece | How it works |
| --- | --- |
| The Location line | Under the Address in Add a lead, in the first call form (the Home block) and in Details. Empty: "No location yet", with Paste location and Ask on WhatsApp. Filled: "Near Sikandra, 6.2 km from the office. From the customer, by Anjali, 25 Nov", with Open in Maps, Copy and Change |
| Paste location | One tap reads what she copied (Ctrl+V on Windows). Arka finds the pin in it, shows a card to check it, and saves on her tap |
| Share to Arka | On Android Arka is in the phone's Share list. From Google Maps or WhatsApp: Share, then Arka. Arka files it on the lead whose Location line she opened last ("Set as Ritu Agrawal's location?"), or asks which lead |
| The check before saving | The card says the distance from the office and, on a phone, the area's name, with See on the map. More than 60 km from the office (Settings): a warning, "This is 212 km from the office. Check what was sent". Outside India: refused |
| Open in Maps | On the Location line, on the visit bar, on the visit's row in My Day and on the technical survey's task. On the phone it opens the maps app with the route from where he is. On Windows it opens Google Maps in the browser. Start the trip (section 4) opens the route in the same tap |
| Ask on WhatsApp | Opens the customer's chat with a saved message that asks for the location of the house where the solar goes, sent while they are at home. Nothing is sent until she taps Send, as today |

**What Arka can read.**

| What the customer sent | How it gets to Arka | What Arka does |
| --- | --- | --- |
| A WhatsApp location (the small map in the chat) | On the phone: open it in Google Maps, then Share to Arka, or copy its plus code. On the PC (WhatsApp Web): click it and copy the link from the browser | Reads the pin from the link or the plus code |
| A Google Maps link, short (`maps.app.goo.gl`) or long | Copy, then Paste location; or Share to Arka | A long link is read on the device. A short link is opened by the server, which finds the pin behind it |
| A plus code ("52G5+8X Agra") | Copy and paste | Worked out on the device, with the office as the nearby place |
| Plain coordinates ("27.1767, 78.0081") | Copy and paste | Taken as they are |
| An Apple Maps link, from an iPhone | Copy and paste | Read on the device |
| A live location | | Not accepted, because it moves and then ends: "This is a live location. Ask for the current location" |
| Anything else | | "Arka could not find a location in this." What she pasted stays in the box |

The exact taps inside WhatsApp are checked on Anjali's phone and PC at the start of the build, and the
shortest way is shown under Paste location as "How to copy a location".

**A pasted pin is a guide; the visit makes it sure.** A customer may send the location from the shop or
the office and not from the house. Section 4 says the place is checked against the pin within 200 m; this
table says what happens in each case.

| Case | What Arka does |
| --- | --- |
| No pin, and the executive taps I have reached | That place becomes the pin, as locked in section 4 |
| A pasted pin, and he reaches within 200 m of it | The pin is marked "Confirmed at the site" |
| A pasted pin, and the meeting starts with the right code more than 200 m from it | The code proves the customer is there, so the visit is Verified. Arka asks "The pin is 640 m from here. Move it to this place?" One tap moves it. A move of more than 1 km shows in the CEO's list with the Not verified visits |
| A pin confirmed at the site, and a later visit is more than 200 m from it | The pin stays. The visit shows "640 m from the pin" and is in the CEO's list |
| A new paste over a pin confirmed at the site | Arka asks before it replaces it. The timeline keeps the old pin |

**What the pin feeds.** "Leave by" on the confirmation call (section 4), the Reached check, the distance
on the lead, the site in a technical survey request (section 8). With a pin from the first call these
work at the first visit, not only from the second.

**Booking a visit without a location** stays allowed: with the address and a call the executive finds the
house, and reaching it sets the pin. Arka asks once at the booking ("No location yet. Ask on WhatsApp?")
and the visit's row says "No location" until there is one.

**Later, with the WhatsApp updates number** (waiting since 22 Oct, already needed for the customer's
code): Arka sends a message with a Send location button, and the customer's answer lands on the lead by
itself, with no paste. Not part of Step 1.

**The decisions: Bharat said yes to all four defaults (R36).**

| # | Decision | Default |
| --- | --- | --- |
| 1 | Booking a visit when there is no location | Allowed. Arka asks once, and the visit's row says "No location" |
| 2 | The warning for a location far from the office | 60 km, in Settings. A warning only; she can still save |
| 3 | Share to Arka on Android, beside Paste location | Yes, in Step 1 |
| 4 | A pasted pin that is wrong, found at the first meeting | One tap by the executive moves it; a move of more than 1 km shows in the CEO's list |

Notes for the thread that builds it (Step 1, Part F):

- `leads.lat` and `leads.lng` stay the pin, and `lead_update` keeps taking them, for Build 15 phones.
- New columns at the end of `leads`: where the pin came from (pasted, shared, set at the site), the text
  as it was pasted, who set it and when, and when it was confirmed at the site.
- A new function sets the pin: it checks that the person works the lead, refuses a place outside India,
  asks for a clear yes before it replaces a confirmed pin, and writes the timeline line ("Location set by
  Anjali, from the customer").
- A server function opens a short link and returns the pin, so the reader is fixed in one place with no
  new build. Long links, plus codes and coordinates are read in plain Dart, with a test for each form.
- Android: the share target in the manifest, through `tool/platforms.sh`. `openMaps` changes from a search
  at the pin to the route to the pin (`https://www.google.com/maps/dir/?api=1&destination=lat,lng`).
- Without network: coordinates, long links and plus codes are read at once. A short link is kept and read
  when the network is back; until then Open in Maps opens the link itself.
- No map inside Arka in this version: that needs a maps key and a bill. See on the map opens Maps.
- Jobs are on hold, so nothing changes there. When Jobs come back, the job's site reads the same pin.

## 17. The update prompt (noted 25 Nov, request R35; approved and locked 25 Nov, 12:26 pm, request R36)

Bharat asked: when a new version is pushed on GitHub, the app should ask the person to update when they
open it, three times in a day, and the update should show in the Updates tab. Is that there already? If
not, note it.

| | Build 15 has (note 48) | New |
| --- | --- | --- |
| Finding a new build | Arka looks at the "Latest test build" release on opening and after 6 hours away | Stays |
| Telling the person | A slim strip at the top, "New build, tap to update". Easy to miss | A popup on opening the app |
| The Updates page | More, Updates: this build, the latest build, Update now, Look again now | Stays, and gains "What is new" |
| Installing | One tap, on Android and on Windows | Stays |

The popup, as noted:

- **When.** On opening Arka while a newer build is out: "A new version of Arka is ready. Build 17, you
  have Build 16", up to three lines of what is new, and two buttons: Update now and Later.
- **How often.** At most 3 times a day on one device, and not twice within 2 hours, so the three are
  spread over the day and not used up in one morning. The count starts again each day. After the third
  Later the strip stays at the top, as today.
- **Never over work in hand.** No popup while a visit is running (from Start the trip to the end of the
  meeting) or while a form or a sheet is open. It comes the next time he is on a list.
- **Later is always allowed.** An older build keeps working.
- **What is new** is written in plain words with each release and shown in the popup and on the Updates
  page.
- **Windows** works the same way.

Built in Step 1, Part G. The count is kept on the device; nothing changes in the database.

## 18. The requirement and the quote PDF: Quote Maker inside Arka (proposed 26 Nov, request R43; approved 26 Nov, 5:23 pm, request R54; built in Build 17)

Bharat, 26 Nov, 10:34 am: a quote is the quote PDF, sent to the customer straight from the app, as the
standalone Quote Maker does; that app comes into Arka as a module. The executive fills an easy requirement
form, then makes the quote himself or sends it to the office. Bharat reads the requirement and makes the
quote, or gives the task to anyone, the one who asked included. Making the quote from a requirement fills
the quote form. Or a better answer, easy to use and flexible. A solution first, no code.
**Proposed. Nothing is built until his yes.** It says how Step 2, part B is built and what can come before
the price list. Sections 6 and 7 stay as locked.

**What Build 16 has, and what is missing.**

| Piece | Today | Missing |
| --- | --- | --- |
| The requirement | One line for each option the customer wants, every save kept as a version; a must at the end of a meeting. The form is the office's: about 45 fields in nine sections | A form for a phone at the customer's house. Its product picks are seven fixed items, not Quote Maker's catalogue |
| The quote | A record: number, size, kit, price, discount, validity. Its file is made outside Arka, in the standalone Quote Maker, and attached (a photo for now). Make the quote opens with the size and the kit from the requirement | Quote Maker itself: the catalogue and the kits, the calculations, the two PDF designs, Send on WhatsApp |
| The quote request | Goes to the Quote desk with a note, the budget, Urgent and who sends. The desk owner makes it or gives it to anyone who makes quotes | It does not carry the requirement: the desk opens the lead to read it, and nothing says which option is asked for. The office choice on a quote task asks for no requirement at all |

**The answer: one quote sheet, three parts, any hand.** A requirement and a quote are one record at two
moments, so nothing is typed twice.

| Part | What it holds | Who fills it |
| --- | --- | --- |
| 1. The requirement | What the customer wants: the connection, the size, the kit and what he asked to change, how he pays, anything special; one option or several | Whoever talked to the customer: the executive at the meeting, Anjali on a call |
| 2. Price and terms | The price, the discount, the payment steps, the validity, which pages and which design | Whoever makes the quote: the executive, the Quote desk, or the person it was given to |
| 3. The PDF | Made by Arka from parts 1 and 2, by the rules of Quote Maker v2.11; shown before it goes; sent on WhatsApp | Arka makes it, a person sends it |

The sheet can change hands at any point, and the next person carries on from where it stands. "I make it"
and "the office makes it" are not two forms: they say who holds the sheet.

**Part 1, the easy requirement form.** For a phone at the customer's house: taps in place of typing, about
a minute for a usual home.

- **Not asked again.** Name, mobile, address and location, DISCOM, sanctioned load, phase, the bill or the
  units, own funds or loan: all from the lead, the first call form and the bill photo, shown as one card
  with Edit.
- **Size.** Arka suggests it from the units or the bill, by Quote Maker's rule; one tap on a size from the
  kit list, or typed. Where the inverter would be above the sanctioned load it says "Load enhancement
  needed" by itself.
- **Kit.** The kits of that size as cards ("3 kW on-grid: Waaree 545 W DCR x 6, Growatt 3 kW, standard
  structure"). One tap fills the panels, the inverter, the structure and the wiring.
- **Changes, only where the customer asked.** On-grid, hybrid or off-grid; the panel brand; the inverter
  brand; the structure height; a battery; extras from a list; a note. For hybrid and off-grid: what must run
  in a power cut (picks with counts), which feeds Quote Maker's off-grid calculator.
- **Office decides** is dropped (request R53, 26 Nov): the office does not decide a part such as the inverter,
  which Arka picks from the size, the type and the phase. An executive unsure of anything sends the whole quote to
  the office with a note.
- **Options.** Add an option copies the line and he changes what differs (3 kW and 5 kW, or two brands).
  Each option is its own quote (Q-0118, Q-0118 B), as today.
- **Two levels of ready, shown live.** Enough for the office: who, the bill or the size, the type, how he
  pays. Enough for the PDF: Quote Maker's must-fill check. What is missing is named ("Inverter brand").
- **The long form stays** as All details, for the office and for unusual jobs. Both write the same record,
  and every save is a version, as today.
- The product picks read Quote Maker's catalogue from Settings, in place of the seven fixed items.

**The fork: who makes the quote.** One sheet after Save, at the end of a meeting, on a lead and on a quote
task.

| Pick | Offered when | What follows |
| --- | --- | --- |
| I make it now | Enough for the PDF, and the price is known: from the kit prices, or typed | Part 2 opens filled; he checks, sees the PDF and sends |
| I make it later | Always | His task, with the due time he picks: today 7 pm by default (request R53) |
| The office makes it | Enough for the office | A quote request to the Quote desk: the requirement as it stands, with the budget, who sends, a note, and the due time: 24 hours by default, or urgent 6 or 2 hours (request R53) |

Arka marks one pick as suggested: I make it now for a kit from the list; The office for a part typed as Not in
our list, for commercial, and above the size set in Settings. He can pick another. (Request R53: hybrid is made
by the executive like on-grid, and off-grid is switched off until it is built.)

**The Quote desk.** A request is one page: who asked and when, its due time, Urgent, the lead's rating; the
requirement in plain words, option by option, with what the office must decide marked; the bill, the site
photos, the location, the notes of the meeting and the technical survey when there is one; the budget.

| Action | What it does |
| --- | --- |
| Make the quote | Part 2 opens filled from the requirement. What the maker changes in part 1 is saved as a new version, and the executive sees what changed |
| Give to | Anyone who makes quotes, the one who asked included, with a note ("use ₹2,05,000", "which structure height?") and a due time. It shows in that person's My Day; the desk keeps it under Being made, with the name, and can take it back |
| Send | By the maker, or back to the executive as Ready to send (the default, as locked): he sees the PDF and sends it in two taps |

The states stay as built: Asked, Being made, Ready, Sent. A late one shows in Needs attention, as built.

**Part 2, price and terms.** Quote Maker's form with its own rules: the price, the discount, the GST note,
the subsidy and the net cost; the payment steps (own funds 35 / 50 / 15; a loan as the token, the bank loan
and the balance; the commercial split; custom lines); the validity; pages on or off; the design.
Since 26 Nov (requests R47 and R48) it also holds the warranty years of the parts that carry one (the panels,
the inverter, the structure, a battery). They come filled from the quote settings and can be changed here for
one quote; the PDF prints what the quote holds, and a part with no years set is left out.

The price comes in three stages, so nothing waits:

| Stage | The price | Needs |
| --- | --- | --- |
| 1, now | The maker types it, as in Quote Maker | Nothing |
| 2, kit prices | One price for each kit and size and one for each extra, typed by the CEO in Settings: a short table. A kit's quote then prices itself, and executives make the usual quotes alone | The kit prices from Bharat |
| 3, the price list | Cost and margin for each item, the lowest price allowed (section 7, as locked) | The part prices from Bharat |

Who may send without asking: a price from the kit prices, with a discount inside the role's limit (section
7: ₹2,000 and ₹5,000), goes straight out. A bigger discount asks the CEO for his one tap OK, as locked. A
price typed by an executive goes out as he said on 25 Nov (request R40) and shows on the Quote desk under
Sent today; a switch in Settings makes it wait for the CEO's OK.

**Part 3, the PDF and sending.**

- **The look, drawn 26 Nov (request R44); it waits for his word.** A fresh design in ST Green's brand, five
  pages for a home on-grid quote: the offer, the system, the savings, price and payment, next steps and terms.
  On the canvas page "Quote PDF" (https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quote) and in
  `design/new-look/quote/`, with a sample PDF; `design/new-look/README.md` has the table. Whether it takes the
  place of the two v2.11 designs or sits beside them is his call.
- **Second round, 26 Nov (request R45, note 77); it waits for his word.** Six new pictures for the parts (the
  panel, the structure, the cable, the inverter, the protection box, earthing). Page 2 two ways: four cards, or
  a table with why each part matters. A short quote of three pages (the offer; every part and why ST Green; the
  steps with what is paid at each), for a customer who wants it brief. The look is named Sunlit.
- **Third round, 26 Nov (request R46, note 78); it waits for his word.** The short quote is drawn for on-grid
  and for hybrid (with a battery). "What you get" is off its page 1; its page 3 draws the six steps as the full
  quote does, with the three payments under them. The full quote has no units graph: three figures stand in
  its place (the roof makes, the home uses, the bill falls by). Each part says why this make or material is
  the better one, not what the part does.
- **What ST Green fits, as Bharat set it on 26 Nov (request R46).** These are rules for the quote, and the
  defaults of the catalogue in Settings, Quote Maker:

  | Part | Rule |
  | --- | --- |
  | Inverter | Deye by default, for on-grid and for hybrid; another make only when the requirement asks for one |
  | Structure | The customer's choice: ZAM (width 160 mm), HDG (width 150 mm) or Pre-GI (normally less). The quote names the one chosen, with its width and its legs, and says why it is good |
  | Cables, AC and DC | Havells or Polycab only; pure copper, not copper coated. 4 sq mm on single phase up to 5 kW; 6 sq mm on three phase from 5 kW; 10 sq mm from 10 kW. The quote picks the size from the phase and the kW |
  | Battery | A hybrid may have one. It is a line of its own in the quote |
  | ACDB and DCDB | Havells or Waaree only (request R48) |
  | Earthing | Done by the Boghi process (his word for how the earthing is done; it is not a make), with a GI rod or a copper bonded rod in each pit, 2 m or 3 m long. The rod and its length are picked in the quote settings and the quote form. In the design: 3 pits, 2 m, copper bonded (requests R48 and R52) |

  Open: his own reason for Deye, in a line, for the full quote; the battery makes and sizes offered. A single
  phase system above 5 kW is given 4 sq mm until he says otherwise. Read from Quote Maker's source on 26 Nov
  (request R51, section 19), to confirm with him: the widths are the structure size that Quote Maker calls
  3-inch or 6-inch (6-inch is about 152 mm, close to his 150 mm); Pre-GI is a 3-inch structure with no warranty
  and is not on the PM Surya Ghar list of structure materials, so a subsidy quote with it gets a warning; the
  structure warranty is 10 years for HDG and ZAM (ZAM set like HDG) and none for Pre-GI; a battery's warranty is
  its maker's (Deye lithium 10 years, Luminous tubular 6 years). He set the earthing right at 4:12 pm (request
  R52): Boghi is the process of doing the earthing, not a make; GI is one kind of rod that goes in it, and copper
  bonded is the other.
- **Fourth round, 26 Nov (request R47, note 79); it waits for his word.** The short quote carries no description
  of the parts: its page 2 is one plain table (the part, what we fit, the warranty). The full quote keeps the
  reasons on its page 2. The warranty of each part is filled in the quote form (Part 2) and printed as filled.
- **Fifth round, 26 Nov (request R48, note 80); it waits for his word.** The table of the short quote has no
  warranty column: its columns are the part, what we fit, and its size and details. The warranties a customer
  asks about (the panels, the inverter, the structure, and a battery when there is one) stand in a band under
  the table, as big years with plain words. The sales executive has a picture of his own. The line that named
  Shravan now reads "A system is only as strong as its weakest part. So an engineer picks each of ours, for
  25 years on your roof." Every headline, make, size and warranty on the PDF is a quote setting (the table
  under Settings, Quote Maker, below).
- **Sixth round, 26 Nov (request R49, note 81); it waits for his word.** He liked a part written as a bold line
  with its detail under it, so the table of the short quote has two columns, the part and what we fit, and
  every row is written that way ("6 × Waaree 540 W" over "TOPCon cells, DCR"). He found its last page
  cluttered and asked for a way out. The page now holds four things, with air between them: the six step
  cards; "How you pay us" as one band of three cells under the three columns of cards (the share, when, the
  amount; the total beside the heading); one closing bar, "Ready to book?" with Call and WhatsApp, with the
  four papers to keep ready as a strip inside it; the terms and the ways to pay as one paragraph of small
  print. The payments carry no numbers of their own, so they are not mixed up with the six steps. The full
  quote keeps its pages.
- Both designs, ST Green Signature and ST Green Classic, with every page of v2.11: residential, commercial
  and off-grid; the bill before and after solar; the generation by month; "Estimates, not guarantees". The
  figures are checked against v2.11's own test figures, so a quote from Arka matches it to the rupee.
- The sales executive on the PDF is the lead's owner, whoever made the quote.
- Preview first. Then Send on WhatsApp: the PDF and Quote Maker's caption go to WhatsApp through the phone's
  share sheet (on Windows as Quote Maker does today), and back in Arka one tap says Sent. Nothing here waits
  for the WhatsApp API; when it comes, Arka sends by itself.
- The PDF is kept with the quote: Send again, Revise (R2, with what changed), Copy to a new option. A
  requirement changed later marks the quote Revise, as today.
- Sent starts the follow-ups by rating and the validity, as built. Booked opens with the quote's price and
  payment plan filled.
- A Not sent list on the Quote desk, as in Quote Maker: quotes made and not sent yet.
- A file made outside can still be attached in place of Arka's PDF (a costing on paper, a special design),
  as today.

**Settings, Quote Maker** (the CEO): the catalogue and the kits, the kit prices, the PDF pages and designs,
the calculations (tariffs, generation, subsidy, the off-grid calculator), the payment terms, the caption.
Filled once from Quote Maker's own export file, so nothing is typed again. Section 19 (request R50) sets out
the catalogue (the product list with brands and models), the dropdowns, the short or full PDF and the
WhatsApp message in detail.

**What can be changed, and where (Bharat, 26 Nov, request R48).** Nothing on the PDF is fixed in its design.
Each of these has a default in Settings, Quote Maker, and the quote form can change it for one quote:

| What | In the quote settings | The default in the design |
| --- | --- | --- |
| The headlines and fixed lines of the PDF | PDF words: every headline and line with its default, and Reset to default. A line with a figure keeps a marker for it, such as the bill or the size | "Every part matters, not only the panels", "You book. We do the rest.", "A system is only as strong as its weakest part", "How you pay us", "Ready to book?", the papers to keep ready, and the rest |
| Structure | The kinds offered, each with its width and its words | ZAM 160 mm, HDG 150 mm, Pre-GI |
| Cables | The makes, and the size by phase and kW | Havells or Polycab; 4, 6 or 10 sq mm |
| Inverter | The default make | Deye |
| ACDB and DCDB | The makes | Havells or Waaree |
| Earthing | The rod (GI or copper bonded), its length (2 m or 3 m), the number of pits. The process is Boghi | 3 pits, 2 m, copper bonded |
| Warranty years | One figure for each part that carries a warranty (the panels have two: power and product) | Panels and inverter as their makers give; the structure and the battery wait for his figures |

The design's own generator already works this way: the words and the values sit in one file
(`design/new-look/quote/gen/qdata.py`, `WORDS` and the rules beside it) and the pages only print them.

**The cases it covers.**

| Case | What happens |
| --- | --- |
| A usual home, own funds | The size is suggested, one tap on the kit, I make it now, the PDF, WhatsApp. No typing once the kit prices are in |
| Two sizes, or two brands | Add an option; two quotes go out, Q-0118 and Q-0118 B |
| The executive is not sure of a part | The office makes it, with a note |
| A loan | Known from the first call form; the payment block prints the token, the bank loan and the balance |
| The load is below the inverter | "Load enhancement needed" by itself, with its line on the quote, by Quote Maker's rule |
| Hybrid | The executive makes it like on-grid, with the battery from the list. Off-grid is switched off until it is built (request R53) |
| Commercial, or a large roof | The connection type, the load, the units and the photos; Arka suggests The office |
| A far away customer, no visit | Anjali fills the same form on a call and sends it to an executive or to the office |
| The office changes the kit | A new version of the requirement; the executive sees what changed before he sends |
| The customer changes his mind after the quote | Change the requirement; the quote shows Revise; R2 goes out with what changed |
| The quote ran out | Send again with a new last day, after a look at the price |
| The CEO is away | He gives it on from the push, or the Quote desk owner is changed in Settings; a late one shows in Needs attention |
| Weak network at the site | The requirement is saved on the phone and goes when the network is back; sending on WhatsApp waits for it |

**The build, in four pieces.** After his yes: the boards first (the easy form, the fork, the desk's request
page, price and terms, the PDF preview), then code, one piece at a time.

| Piece | What | Needs |
| --- | --- | --- |
| Q1 | The requirement that travels: the easy form, Office decides, the two levels of ready, the fork, the request carrying the requirement, the desk's request page, Give to with a note and Take back | Nothing from outside |
| Q2 | Quote Maker's engine: the catalogue, the kits and the calculations in Settings, filled from the export file and checked against v2.11's test figures | The v2.11 source and its export file |
| Q3 | The PDF and sending: first a home on-grid quote in both designs, shown beside the same quote from v2.11; then the hybrid, off-grid and commercial pages; the preview, Send on WhatsApp, the Not sent list | The v2.11 source and three of its PDFs |
| Q4 | The kit prices, the discount limits and the CEO's OK | The kit prices |

**Needed from Bharat.**

- The Quote Maker v2.11 source arrived again on 26 Nov, 3:46 pm (request R51; what it has is in section 19) and
  is kept in the repository as `reference/quote-maker/` since request R52. Still wanted: its settings export from
  the office PC if the office copy has changed since 26 Oct (kits, field executives, brands, logos).
- The kit prices, whenever he is ready (stage 2 of the price).

**The decisions, with their defaults.**

| # | Decision | Default |
| --- | --- | --- |
| 1 | One quote sheet in three parts that changes hands, with the easy form in front of the long one | Yes |
| 2 | Office decides on every product pick | Dropped on 26 Nov (request R53) |
| 3 | Kit prices before the full price list of section 7 | Yes |
| 4 | A price typed by an executive goes out without the CEO's OK and shows under Sent today; a Settings switch makes it wait | Yes, the switch off, as he said on 25 Nov |
| 5 | Arka suggests The office for commercial, Not in our list, and above 10 kW (Settings); since request R53 not for hybrid, and off-grid is switched off | Yes |

**Limits, said plainly.**

- How the phone draws the PDF is settled in piece Q3, after reading the source: printing Quote Maker's own
  page designs through the phone's and the PC's web view, or drawing both designs again in the app's PDF
  engine. Either way the result is laid beside v2.11's PDF page by page before Bharat sees it.
- Arka cannot know that the WhatsApp message went: the person says Sent, until the WhatsApp API.
- The quote page link for the customer waits for the domain.
- Quotes and settings saved in v2.11 on the office PC come over once, through its export file.
- Jobs are on hold, so nothing changes there.

## 19. The quote module: the product list, the PDF and WhatsApp (proposed 26 Nov, request R50; approved 26 Nov, 5:23 pm, request R54; built in Build 17)

Bharat, 26 Nov, 3:21 pm: every quote makes its PDF in the new design; Send on WhatsApp sends the PDF and the
message together, the message being the one Quote Maker had, with the names and figures filled in by itself;
in the quote settings he picks the long or the short PDF, the short one by default; the quotation app's settings
and its way of making a quote come into Arka: the dropdowns, the brands and the models of each brand, adding
new brands. First note his features, look at what the quotation app has, then write what to build. No code.
**Proposed. Nothing is built until his yes.** It adds to section 18 (Part 3 and Settings, Quote Maker) and
changes nothing locked.

**What was looked at.**

- **Quote Maker v2.11.** Its source was shared in the first thread on 1 Nov and went with that session. Bharat
  attached it again on 26 Nov at 3:46 pm (request R51): what it has is the table under "What Quote Maker v2.11
  has", below.
- **Arka today (Build 16).**

  | Piece | Today |
  | --- | --- |
  | Product picks | In the requirement form, a brand field, then a model field (a wattage for panels): pick from the list or type in the same field, as Quote Maker does. A typed one is saved as Not in our list ("its price comes from Shravan"); a listed one fills its specs (a panel's cell type, glass and DCR; an inverter's kW and type; a battery's type and kWh) |
  | The list | Seven items written into the app (`app/lib/modules/leads/leads_products.dart`): four Waaree panels, two Growatt inverters, one Luminous battery. No screen changes it: a new brand or model needs a new build |
  | Structure, cables, earthing | Fixed choices for the structure (material, mounting, the leg heights). No fields for cables, ACDB and DCDB or earthing |
  | WhatsApp | Saved messages in Settings, Sales, with blanks (`{name}`, `{staff}`, `{company}`, `{visit}`, `{quote_no}`, `{valid_until}`) filled when WhatsApp opens. Arka sends nothing itself, and no file goes with a message |
  | Quote settings | Settings, Sales: how long a quote is valid (15 days), the follow-up days after a quote, the Quote desk's owner and due times; discount limits by role |

**What Quote Maker v2.11 has** (read from its source on 26 Nov, request R51). Built by Shravan Chaudhary as a
Windows app that works offline, v2.0 to v2.11 from 23 to 26 Oct 2026; its guide is `GUIDE.md` in the source.

| Area | What it has |
| --- | --- |
| The quote form | In order: the customer (home or business; the field executive, whose mobile fills in); the connection (the sanctioned load, the phase rule, meter work with load enhancement set by itself when the inverter is above the load, the units or the bill with the size that fits); the system (kits first; on-grid, hybrid or off-grid with a calculator; the size); panels; inverter; battery; structure, wiring and protection; price and payment; dates and status. A must-fill lock keeps Save PDF and Send on WhatsApp closed until the required boxes are filled |
| The dropdowns | Every ▾ box is a list that also takes typing. Panels go brand, then type (TOPCon, Bifacial, HJT), then watt, and only the watts in stock show. The inverter's size is suggested from the system size and the phase. Batteries go chemistry (lithium, lead-acid, or No battery), brand, size, filtered by the inverter's battery voltage, with the quantity worked out. The steel brand list follows the structure. A box the app filled and a person changed shows "↺ auto" to go back |
| The product list | Settings, Products. Panels: Waaree (550 W bifacial; 580, 605 and 615 W TOPCon), Adani (620 to 630 W), Premier Energies (580 to 625 W), UTL (600 W), Reliance (710 W HJT), Avaada (720 W, non-DCR), Tata (no rows yet); each row has its spec line, product and power warranty and a DCR tick. On-grid inverters: Havells and Luminous (10 years), Polycab (8 years), sizes by phase with "supports up to". Hybrid inverters: Deye (5 years), V-TAC, Su-Kam. Batteries: lithium (Deye, V-TAC, Cellcronic, Flowatt) and lead-acid (Luminous, Exide, Livguard). Off-grid PCUs (Luminous, UTL, Livguard, Microtek) and solar drives (Veichi, INVT, Delta, Shakti). Structures: Pre-GI 3-inch (no warranty, not on the PM Surya Ghar list), HDG 3-inch and 6-inch, ZAM 6-inch (10 years each), aluminium rails; steel brands for each; legs 4×6, 6×8 and 8×10 ft. Wiring: AC Havells, DC Polycab, 4 sq mm on single phase and 6 on three phase. ACDB and DCDB: Havells, Polycab, Standard make, Reliance, Schneider. Earthing: Boghi or standard chemical, 2 m or 3 m |
| Adding and removing | Add panel brand, Add watt, Add size, Add battery brand, Add structure; Delete brand; untick In list to hide a size not stocked; brand logos, 11 built in |
| Kits | A grid on the quote, a row for each size and a button for each brand; one tap fills the system; an optional price; Save as kit |
| Settings | Five groups with a search box: company and team, quotation PDF, products, calculations, lists. Export and import one file; each laptop keeps its own quote numbers |
| Calculations | 4.2 units per kW a day with an Agra month by month pattern; the customer's bill worked out slab by slab before and after solar (UPERC tariffs, net metering to 31 March, ₹2 a unit for what is left); the subsidy; payback and ROI; business tariffs (LMV-2, LMV-4B, LMV-6) and the tax benefit; the off-grid calculator. Its own tests check the figures |
| The PDF | Two designs, ST Green Signature and ST Green Classic, of about eight to ten pages (cover, generation, ROI, timeline, components, offer and terms, the bill, environment, what runs on off-grid, thank you), switched on or off for homes, businesses and off-grid; every sentence in one words file, with variants for business, hybrid, loan and each structure; "Estimates, not guarantees" on every page with figures; the comparing-quotes checklist |
| WhatsApp | The caption ("Namaste {customer name} ji", with the expert's name) in Settings, with a preview. Send on WhatsApp puts the PDF on the clipboard and opens the customer's chat with the caption typed; Ctrl+V and Enter send it, and the quote is marked Sent with the time. A Not sent list; the statuses Not sent, Sent, Booked, Lost |
| Quotes | Numbers like STG/Q/26-27/R-004 (R for homes, C for businesses); valid 7 days; every change kept as a draft; Duplicate makes option B; a CSV of all quotes |

**What it changes in this plan.**

- The product list takes Quote Maker's shape: panels by brand, type and watt; inverters by brand, phase and size;
  batteries by chemistry, brand and size; structures with their steel brands; In list; kits; "↺ auto"; the
  must-fill lock. It is filled from this source's defaults, and from the office PC's export file if the office
  copy has changed since 26 Oct.
- Arka adds, on top: one list for every phone and PC (Quote Maker's lives on one PC); a right for who edits it;
  retire in place of delete; Add to our list from the quote; the weekly list of typed parts; the DCR filter on a
  subsidy quote; a copy of each part kept on the quote; and later the inventory.
- Bharat's rules change its list: Deye on-grid sizes are added and made the default (Quote Maker has Deye only
  as a hybrid inverter); ACDB and DCDB become Havells or Waaree; the cable gets the 10 sq mm step from 10 kW
  (Quote Maker sizes it by phase only). The wiring keeps Quote Maker's four choices: AC and DC, AC only, DC only,
  or the customer's own.
- Earthing follows his words (request R52): Boghi is the process, and the pick is the rod, GI or copper bonded,
  with its length. Quote Maker lists Boghi under its earthing makes.
- Sending, stage 1, is what Quote Maker already does on the PC; on the phone the share opens the customer's chat
  with the PDF and the caption attached.
- The caption comes over word for word. The design's longer message, sent when the caption is empty, is in Hindi
  written in English letters; Arka keeps the English caption only, unless Bharat says otherwise.
- Quote numbers: Quote Maker's family, which customers know (STG/Q/26-27/...), in place of Arka's Q-0118, worked
  out for a customer with several requirements in section 20 (request R52): STG/Q/26-27/0124, then -B for a second
  requirement and Rev 2 for a changed quote. Arka's validity setting (15 days now) stays in place of Quote Maker's
  7 days.
- The PDF's sample figures move to Quote Maker's engine when it is ported: its Agra pattern and its bill worked
  out month by month replace the stand-ins in `design/new-look/quote/gen/qdata.py`.

**The licence.** Quote Maker's `LICENSE.txt` says the software, its designs, its settings and data files and its
guide belong to Shravan Chaudhary; copying, changing or adapting any part needs his written licence, and ST Green
uses it on the terms of its agreement with him. ST Green's own material in it (its name, prices, rates, staff and
business details) belongs to ST Green. **Closed on 26 Nov, 4:12 pm (request R52):** the product owner said he is
Shravan Chaudhary, the author named in the licence. So Quote Maker's rules, calculations, words and designs come
into Arka, and its source is kept in the repository as the archive he attached (`reference/quote-maker/`, with a
note on how to read it). The credit "Developed by Shravan Chaudhary" and the copyright notices stay wherever its
code or designs are used, as the licence asks; where the credit shows in Arka is his call.

**Part 1: the product list.** One list of everything ST Green fits, in Settings, Quote Maker, Products. It
replaces the seven fixed items and feeds every dropdown, the kits, the PDF and its warranty band. Later the same
list is the inventory's item list (stock, serials, dispatch), so an item is set up once.

| Category | A brand has models, and a model holds |
| --- | --- |
| Solar panels (modules) | Watt peak; the cell (Mono PERC, TOPCon, HJT); bifacial or not; DCR or non-DCR; ALMM listed; product and power warranty years |
| Inverters | Capacity in kW; the type (on-grid string, hybrid, off-grid PCU, micro); single or three phase; a monitoring app; warranty years |
| Batteries | The chemistry (LFP lithium, tubular lead-acid); capacity in kWh, or volts and Ah; warranty years |
| Structure | The material (ZAM, HDG, Pre-GI); the width (160 mm, 150 mm); standard or elevated; the usual legs; warranty years |
| Cables | DC or AC; the size (4, 6 or 10 sq mm); pure copper. The size is picked by the rule of section 18 |
| ACDB and DCDB | The box; the phase; with a surge guard |
| Earthing | The rod: GI or copper bonded; its length (2 m or 3 m); the number of pits; the Boghi process; the lightning arrester |
| Extras | Anything else that is quoted, such as a monitoring dongle, extra cable or a raised structure, each with its unit |

- **A brand** holds its name, its category, the "why" line the full PDF prints (such as "India's largest panel
  maker"), and warranty years that its models take by default.
- **A model** holds what its category asks and its label in the dropdown ("545 W TOPCon bifacial, DCR";
  "3 kW on-grid, single phase"). For the CEO only it also holds its cost and its price (stage 3 of the price,
  section 18). A datasheet PDF can be kept with it and sent if a customer asks.
- **Add a brand, add a model** in Settings, with the category's fields as one-tap picks. A model or brand is
  **retired**, never deleted: old quotes keep it and new quotes stop offering it. One brand or model in a
  category can be **the default** (Deye for inverters, section 18). The list has a search; its order is set by
  hand, and the dropdowns put the default first and then the most quoted.
- **Who changes it:** the CEO, and anyone he gives the new right "Edit the product list" (Pankaj, the inventory
  manager, is the natural one). Everyone else picks from it.
- **Filled once** from Quote Maker's export file (its brands, models, kits, caption and PDF words), so nothing
  is typed again. Until the file comes, the list can be typed in once in Settings.

**Part 2: the dropdowns, in place of typing.**

- Every part of the quote is two dropdowns, the brand, then the models of that brand, each with a search.
  Picking a model fills the rest of the part.
- **Only what fits is offered**, with Show all under the list: inverters of the system type (on-grid, hybrid,
  off-grid) and of the connection's phase, the closest sizes first; batteries only for hybrid and off-grid; DCR
  panels only while the PM Surya Ghar subsidy is picked (a non-DCR panel says "no subsidy").
- **Worked out, not typed:** the panel count from the size and the watt, with the kWp shown; the cable size from
  the phase and the kW; the structure width from the material; "Load enhancement needed" when the inverter is
  above the sanctioned load.
- **Kits first:** the kits of the size show as cards, and one tap fills every part. Then only what the customer
  asked is changed.
- **Not in our list:** a part not in the list is typed in the same field, as now, and marked on the quote. Whoever
  holds the right sees Add to our list inside the dropdown itself. The CEO sees what was typed in the week in one
  list, with Add to the list, or Same as, which merges a typed "waree 545" into "Waaree 545 W TOPCon".
- **No Office decides** on a part (request R53): an executive unsure of anything sends the quote to the office
  with a note.
- **The quote keeps a copy** of each part as it was picked, so a later change to the list never changes a quote
  already made or sent.

**Part 3: the PDF.**

- Every quote makes its PDF by itself, in the approved Sunlit design, from the quote's own fields: the customer,
  the parts from the list, the warranties from the list (or as changed on this quote), the price, the payments
  and the executive.
- **Short or full:** Settings, Quote Maker, PDF has Short (3 pages) and Full (5 pages); **Short is the default**.
  One quote can be switched, such as the full one for a bank loan file.
- Arka draws the PDF itself, on the phone or the PC, the same on both and with no network needed at the site. It
  is checked page by page against the approved boards.
- On-grid and hybrid first, as drawn; then commercial and a loan's payment block. Off-grid is switched off in
  the quote maker until it is built (request R53).
- The file is named as section 20 sets out ("ST Green Quote 0124-B, Manoj Tiwari, 5 kW hybrid.pdf") and kept with
  the quote: Send again uses it, and a revised quote (Rev 2) makes its own.

**Part 4: the WhatsApp message.**

- Settings, Quote Maker, WhatsApp message: the text with blanks, put in by tapping chips, with a preview on a real
  lead. The blanks: the customer's name, the size, the system type, the quote number, You pay, the subsidy, the
  net cost, saves a month, valid until, the executive's name and phone, the company. The default text is
  Quote Maker's own caption, from its export.
- Three texts: a new quote; a revised quote, which says what changed (Arka knows it, such as "Rev 2: 4 kW to 5 kW");
  and a quote sent again after it ran out.
- In stage 1 (below) the filled message can be changed for one send before it goes.

**Part 5: sending, in two stages.**

| Stage | When | What happens |
| --- | --- | --- |
| 1 | With the build. No WhatsApp API needed | Send on WhatsApp makes the PDF and fills the message. On the phone it opens the customer's chat with the PDF and the message attached, and the executive taps Send. On the PC it opens the chat with the message typed and the PDF ready to paste (Ctrl+V), then Enter. Back in Arka one tap says Sent, and the follow-ups start. The exact taps are checked on the office phones at the start of the build. The office phones use WhatsApp Business (request R52), so that is the app Arka opens |
| 2 | Once the WhatsApp updates number and Meta's verification are done (waiting since 22 Oct) | Send sends it from ST Green's own number by itself, with nobody's phone in hand, so the Quote desk can send too. Delivered and read show on the quote, and a reply from the customer lands on the lead |

What stage 2 needs and costs: a message template approved by Meta, of the utility kind, with the PDF as its
document header and the blanks in its text. Meta reviews a template in up to 24 hours, and changed wording is
reviewed again, so the wording is set once and the blanks carry the names and figures. Meta charges for each
delivered message: in India about ₹0.115 plus GST when it files the template as utility (about ₹0.86 if it files
it as marketing), so 150 quotes a month cost about ₹20 to ₹155 with GST. Since 1 Oct 2026 utility messages are
charged inside the 24 hour window too. The customer's consent to WhatsApp messages is recorded on the lead, as Meta asks.

**Settings, Quote Maker, as one page (the CEO).**

| Group | What it holds |
| --- | --- |
| Products | The list: categories, brands, models; retire; the default |
| Kits | A kit for each size and system type, made from the list; its price (stage 2 of the price) |
| PDF | Short or full by default; the headlines and fixed lines (section 18); the default warranty years; pages on or off in the full PDF |
| WhatsApp message | The three texts with blanks, and the preview |
| Calculations | The tariff, the generation pattern, the subsidy, the off-grid calculator (from Quote Maker) |
| Payment terms | 35 / 50 / 15, a loan, the commercial split, custom lines |
| Import | Quote Maker's export file, once |

The validity, the follow-up days, the discount limits and the Quote desk stay in Settings, Sales, where they are.

**The build, as pieces of section 18.** Q1 (the requirement that travels) and Q4 (the prices) stay as written.

| Piece | What | Needs |
| --- | --- | --- |
| Q2a | The product list and the kits in Settings, the import, and the dropdowns in the requirement and the quote | The export file (or the list typed in once) |
| Q3 | The PDF drawn by Arka (short and full; on-grid and hybrid first), Short or full in Settings, the WhatsApp message with blanks, sending in stage 1 | Nothing more |
| Q5 | Sending in stage 2 | The updates number, Meta's verification, an approved template |

**The decisions, with their defaults.**

| # | Decision | Default |
| --- | --- | --- |
| 1 | One product list for quotes, and later for the inventory | Yes |
| 2 | Who edits it | The CEO, and anyone he gives the right to |
| 3 | A part not in the list can still be typed, marked Not in our list, with Add to our list for those with the right | Yes |
| 4 | The dropdowns offer only what fits, with Show all | Yes |
| 5 | The short PDF by default, and one quote can switch | Yes |
| 6 | Sending in two stages: stage 1 with this build, stage 2 with the WhatsApp API | Yes |
| 7 | Arka draws the PDF itself, so it works with no network | Yes |
| 8 | Quote numbers in Quote Maker's family, as section 20 sets out (STG/Q/26-27/0124, then -B and Rev 2) | Yes |

**Needed from Bharat.**

- Its settings export from the office PC (Settings, Export) if the office copy has changed since 26 Oct.
- The starting list of products; more come day by day (request R52).
- His word on the two answers read from Quote Maker (the structure size and the structure warranty), and his
  yes on sections 18 and 19.

Answered on 26 Nov, 4:12 pm (request R52): he is Shravan Chaudhary, so the licence question is closed; the office
phones use WhatsApp Business; Boghi is the earthing process, and the rod is GI or copper bonded.

## 20. Making a quote: the flow, the quote file and the quote number (draft 26 Nov, requests R52 and R53; approved 26 Nov, 5:23 pm, request R54; built in Build 17)

**Built (Build 17, 26 Nov).** The contract is `docs/build-17.md`; the app's module is `app/lib/modules/quotes`
(its guide `MODULE.md`); the test list is "Build 17: what to test" in `docs/testing-notes.md`. On top of this
section, request R55: four WhatsApp texts, picked by Arka from what went to that customer before (the first
quote, a changed quote Rev 2 with what changed, another option, the same quote again), all in Settings, Quote
Maker. Prices by product (Q4) and sending by itself (Q5) are not built.

The product owner, 26 Nov, 4:12 pm: is there a smart way to make a quote and to set it up, as flexible as Quote
Maker and better in its screens and its whole process? First a draft of how it works, with the screens on the
phone and the PC, in the new look; no code. He will feed the products day by day, after a starting list. The
office phones use WhatsApp Business. The quote number or name should be good where one customer has several
requirements. Prices come later, product by product, so that an executive only picks the products; that is not
planned here.
**A draft. Nothing is built until his yes.** It stands on section 18 (one quote sheet that changes hands) and
section 19 (the product list, the PDF, WhatsApp), and it replaces what they say about the quote number. The
screens are on the canvas page "Quote maker: draft"
(https://claude.ai/artifact/RVv8En3DA9Mwi1NLY7oR5a#page-quotemaker) and in `design/new-look/quotemaker/`.

**The idea: a quote is built on the table the customer will read.** Page 2 of the PDF is a table: the part, and
what we fit. The quote screen shows that same table, filled by a kit. A tap on a row changes that part. So nobody
fills a form and then hopes the PDF is right: what is on the screen is what is printed.

**What stays from Quote Maker, and what gets better.**

| | Quote Maker v2.11 | Arka |
| --- | --- | --- |
| Where it works | One Windows PC | Every phone and PC, with one product list and one run of numbers. A draft can be made at the site with no network |
| The customer | Typed for every quote | Comes from the lead: name, mobile, address, DISCOM, load, phase, bill. Not typed again |
| The form | One long form in nine blocks | One screen: size and type, a kit, the system as the PDF's own table, price and terms |
| Flexibility | Every box takes typing; kits; "↺ auto"; Save as kit | Kept, on every part: pick it, type it, or leave it to the office; Auto with one tap back; kits; Save as kit; a line added or left out |
| Several requirements | Duplicate makes option B | The customer's quote file: options A, B, C side by side, each with its name, number, state and price |
| The PDF | Seen after Save PDF | Live beside the form on the PC; one tap away on the phone |
| Products | Lists in Settings on that PC | One list for everyone, fed day by day: in Settings, from the phone, or from the quote where a part was typed |
| Sending | The PDF on the clipboard, then Ctrl+V | The phone hands the PDF and the message to WhatsApp Business together |
| After sending | A status in a list | The follow-ups start, the last day counts down, a changed requirement marks the quote Revise |
| Numbers | Each laptop keeps its own | One counter on the server |

**The flow.**

1. **Open it from the lead.** New quote on the lead; I make it now at the end of a meeting; a quote task in My
   Day; Make the quote on the Quote desk. On the PC also Quotes, New quote, then the lead by name or mobile. The
   customer's details come with it.
2. **Size and type.** On-grid, hybrid or off-grid, and the size as chips. The size that fits the bill is marked.
   What the requirement already holds is filled.
3. **A kit.** The kits of that size and type show as cards, and one tap fills every part. No kit is also a pick:
   the table starts empty.
4. **The system.** The table of the PDF. He changes only what the customer asked: a tap on a row opens the picker
   (below).
5. **Price and terms.** The price is typed for now. The subsidy, the net cost, the payment steps, the last day
   and the warranty years fill in from the settings, and each can be changed for this quote.
6. **The check.** A line at the bottom says "Ready for the PDF", or names what is missing ("2 things left:
   Battery, Price"), and a tap goes there. Nothing stops him before that: the draft saves itself as he goes.
7. **Preview.** The PDF as the customer gets it, Short or Full.
8. **Send on WhatsApp.** The PDF and the message go to WhatsApp Business; back in Arka one tap says Sent.
9. **After.** Sent starts the follow-ups. From the quote file: Send again, Revise, Add an option, Booked.

At any step **Finish later** hands it on, to himself or to the Quote desk, each with a due time ("At a visit or
not", below). The desk opens the same screen on the PC and carries on.

**At a visit or not: one quote screen, and who makes it (request R53, 26 Nov, 5:02 pm).** He asked: at a
visit or not, the executive makes the quote from the lead page; is the requirement a form apart from the quote,
and at a visit should he take the requirement or fill the quote straight away? He keeps the quote work for himself
with a due time, or sends it to the office, due in 24 hours by default, with urgent choices such as 2 or 6 hours.
The office does not decide the inverter. Off-grid is switched off for now, shown as being built.

**One form: the requirement is the top half of the quote.**

| Half | What it holds | Filled |
| --- | --- | --- |
| 1. What he wants (the requirement) | The customer card from the lead (the connection, the bill, how he pays; Edit); size and type, on-grid or hybrid; a kit; the parts as the PDF's table; what the customer asked to change; More details, folded: the roof, the roof design, how the requirement was got, notes | Always first |
| 2. Price and terms | The price (typed for now), the discount, the subsidy and the net cost (worked out), the payments, the last day, the warranty years | When the quote is made |

Saved after half 1 it is a requirement; filled to the end it is the quote. The requirement form of Build 16
becomes half 1: its connection facts sit on the customer card, its system and parts in the table, and the rest
(the roof, the roof design, how it was got, notes) under More details. Every save is kept as a version, as today,
and the saved requirement of an older lead opens as half 1 of its option A.

**At a visit or not, the same screen from the lead page.**

| | At a visit | Not at a visit: a call, WhatsApp, a walk-in, a customer back after months |
| --- | --- | --- |
| Where it opens | The meeting screen's Requirement line, or the lead page's Quote | The lead page's Quote: his quote file, then New quote or Continue |
| What is a must | Half 1 of at least one option, with the photos, before End the meeting (section 15, unchanged) | Nothing: he fills what he can |
| The customer wants the price now | He fills half 2 and sends it there; End the meeting then shows Quote sent | He fills both halves and sends it |
| Not now | End the meeting asks who makes the quote | Finish later asks who finishes it |

A quote made without a visit says "before the visit" in Progress (section 3), so the visit still shows as not
done. Anjali, on a call, fills half 1 and sends it to the office.

**Who makes the quote, and by when.**

| Choice | What follows | Due |
| --- | --- | --- |
| Make it now | Half 2, the PDF, Send on WhatsApp | None |
| I finish it later | His own task in My Day: "Make the quote: Manoj Tiwari" | His pick: today 7 pm (the default until 5 pm; after that tomorrow 12 pm), tomorrow 12 pm, or a time he picks |
| The office makes it | A quote request on the Quote desk (Shravan by default) with a note for anything he is unsure of. When it is made it comes back to him to send, or the office sends it: his choice, as built | 24 hours by default; urgent: 6 hours or 2 hours |

- **Hours that skip closed time.** 24 hours is the same time on the next working day, so a request on Saturday
  evening is due on Monday evening, not on the Sunday nobody is in. Urgent hours count office hours only
  (Settings: today 10 am to 7 pm): a 2 hour request at 6:30 pm is due at 11:30 am the next working day. Each
  choice shows the time it gives ("24 hours: Fri 4:31 pm"), so nobody works it out.
- An urgent request rings the Quote desk with a push and stands first on the desk with its time left. A late
  quote, his own or the office's, shows in Needs attention, as built. The desk can still give a request to
  anyone, with the same due time or a new one.
- The figures (today 7 pm, tomorrow 12 pm, the switch at 5 pm; 24, 6 and 2 hours) sit in Settings, Sales.
- What changes from Build 16: the desk's due rule (by 7 pm when asked before 4 pm, else by noon the next working
  day; section 7) becomes 24 hours; the Urgent switch (2 office hours) becomes the choice of 6 or 2 hours; his own
  task, due by 7 pm, gets his pick of time; End the meeting's quote choice gets the due times.

**No part is left to the office.** The office does not decide the inverter or any other part. The kit and Arka's
rules fill every part: the inverter from the size, the type and the phase (Deye by default), the panel count and
the cable size; such rows say Auto. A part not in the list is typed. An executive unsure of anything sends the
whole quote to the office with a note ("10 kWh battery, or 5?").

**Off-grid is switched off.** The type shows On-grid and Hybrid; Off-grid shows greyed with "Being built" and
cannot be picked, on the phone and the PC. Off-grid PCUs and solar drives stay out of the dropdowns until it is
built, and Add an option offers no off-grid. Quote Maker's off-grid calculator and pages wait with it.

**Seven rules that make it quick.**

| # | Rule | On the screen |
| --- | --- | --- |
| 1 | Nothing is asked twice | The customer's card comes from the lead, with Edit |
| 2 | A kit first, then only the changes | One tap fills the table |
| 3 | Every part has two ways | Pick it from the list, or type it (Not in our list). Unsure of something? The whole quote goes to the office with a note (request R53) |
| 4 | Arka works out what it can, and says so | The inverter from the size, the type and the phase (Deye by default), the panel count, the cable size, the structure width, the subsidy, load enhancement. Such a row says Auto. A person can set it by hand, and one tap gives it back to Arka |
| 5 | Only what fits is offered | Inverters of the right type and phase, the closest size first; DCR panels on a subsidy quote; batteries the inverter can take. Show all is always there |
| 6 | One search finds a make or a model | "waa 580", "deye 5" |
| 7 | A warning never blocks | "Non-DCR panels: no subsidy on this quote", "Pre-GI is not on the PM Surya Ghar list", "5 kW on a 3 kW connection: load enhancement added" |

**The picker: one way to choose any part.** A sheet from the bottom on the phone, a dropdown in place on the PC,
the same for every part.

- The title is the part, and the line under it says what fits ("Hybrid, single phase, for 5 kW").
- A search box; then the makes as chips, the default first and then the most quoted; then the models of the chosen
  make, the best fit first.
- One tap picks a model and closes the picker. What follows from it is worked out again (the panel count, the
  battery that fits, the cable).
- At the foot, always: Show all, and Not in our list (type it). Those with the right also see Add to our list.
  There is no Office decides (request R53).
- What each part asks. Panels: the make, then the watt (its cell and DCR show in the name); the count is worked
  out. Inverter: picked by Arka from the size, the type and the phase (Deye by default), changed only when the
  customer asks for another make. Battery: lithium or lead-acid, the make, the size; how many is worked
  out. Structure: the material, standard or raised, the legs. Cables: the make for AC and for DC; the size is
  worked out. ACDB and DCDB: the make. Earthing: the rod (GI or copper bonded), its length and the number of pits,
  done by the Boghi process.
- Add a line puts in an extra (a monitoring dongle, extra cable, meter work). Leave out removes a line the
  customer brings himself, and the PDF says so.

**The customer's quote file.** One file for each lead. It holds every requirement the customer asked for, as
options.

- Each option is a quote of its own, with a name that Arka makes from what it is: "5 kW on-grid", "5 kW hybrid,
  5 kWh battery". Where two options differ only by a make, the make is added ("5 kW on-grid, Adani"). The name can
  be changed.
- **Add an option** starts from the one already there, with one difference picked in one tap: another size, hybrid
  with a battery, another make of panels. Or it starts from a kit, or empty. Arka applies the difference by the
  rules (a hybrid swaps the inverter and asks for the battery) and marks what changed.
- On the phone the options are cards. On the PC they are tabs, and Compare puts two side by side with the
  differences marked.
- **A revision.** Changing a quote that was sent makes Rev 2 of that option. Arka writes what changed ("HDG to
  ZAM; ₹2,95,000 to ₹3,02,000") for the message and for the file. The earlier PDF stays in the file. A draft that
  was never sent has no revisions: it is simply changed.
- **When he books,** Booked is marked on one option and the others close as Not chosen, with no reason asked.
- A different site of the same customer (his shop) is a new lead with its own file; each lead names the other.

**The quote number.**

| Piece | Example | What it is |
| --- | --- | --- |
| The prefix | STG/Q | ST Green, quotation. A setting |
| The year | 26-27 | The financial year, April to March, in which the file was opened |
| The file | 0124 | The customer's quote file. A running number given by the server, so two phones can never give the same one. It starts again at 0001 each April |
| The option | -B | The second requirement of the same customer; then -C, -D. The first has no letter |
| The revision | Rev 2 | A sent quote that was changed. The first has no Rev |

One customer, as an example (Manoj Tiwari):

| When | He asks for | The quote |
| --- | --- | --- |
| Mon 23 Nov | 5 kW on-grid | STG/Q/26-27/0124 |
| Tue 24 Nov | A ZAM structure in place of HDG | STG/Q/26-27/0124, Rev 2 |
| Thu 26 Nov | Also a hybrid with a battery | STG/Q/26-27/0124-B |
| Later | A quote for his shop | A new file, STG/Q/26-27/0131 |

- **In the app** the name comes first and the number is short: "B · 5 kW hybrid" with "0124-B". Search takes
  "124", "124b", a name or a mobile. On a call it is said "one two four B".
- **On the PDF** the full number, with "Rev 2" before the date when it is one.
- **The file** is named "ST Green Quote 0124-B, Manoj Tiwari, 5 kW hybrid.pdf" (a file name cannot hold a slash).
- A number is given when the quote is first saved. A draft made with no network shows "Draft" until the phone is
  back online; it cannot be sent before that anyway.
- A number that went to a customer is never used again and never renamed.
- Quote Maker's letter for the kind of customer (R for homes, C for businesses) is left out: beside an option
  letter and Rev it reads like one of them. Arka knows a home from a business from the lead. Quotes already sent
  from Quote Maker keep their numbers. Arka starts above Quote Maker's last number of the year (a setting, such as
  0101), so an old and a new quote never look alike.
- Settings, Quote Maker, Quote numbers: the prefix, the number of digits, the next number.

**Feeding the product list, day by day.** The list starts with what Quote Maker already holds (its makes and
sizes, read from its source) and the starting list he gives. After that it grows through four doors, and none
needs a new build:

| Door | Where | How |
| --- | --- | --- |
| Paste a list | Settings, Products, on the PC | Lines such as "Waaree 580 W TOPCon DCR" are read into make, watt, cell and DCR, shown as a table to check, and added in one tap. Good for the starting list and for a distributor's list |
| Add a make, add a model | Settings, Products, on the PC or the phone | The category's fields as one-tap picks; the warranty years come from the make |
| From a quote | The picker | A part typed as Not in our list has Add to our list beside it, for those with the right |
| Typed in quotes | Settings, Products | What the team typed this week, with how often: Add, Same as (merges "waree 580" into "Waaree 580 W TOPCon"), or Leave |

A product needs a make and a model to be quoted, nothing more: no price is asked. Each one can be switched off
(not offered, kept on old quotes), and one in a category is the default. When prices come (his note of 26 Nov; not
planned here), a price sits on the same row.

**The phone and the PC.**

| | Phone | PC |
| --- | --- | --- |
| Shape | One column. Each choice is a sheet from the bottom | Three areas: the options as tabs, the builder, the PDF |
| The PDF | The Preview step | Live on the right, changing as he picks |
| Picking | The picker sheet | A dropdown in place: type to search, the arrow keys, Enter |
| The check | A bar above the main button, always in sight | Above the PDF |
| Best for | The customer's house; a usual quote | The Quote desk; unusual quotes; two options side by side; the product list |

**Sending with WhatsApp Business** (stage 1 of section 19). Send on WhatsApp makes the PDF, fills the message and
hands both to WhatsApp Business, for the customer's chat. The executive taps Send there. Back in Arka it asks "Did
it go to Manoj?", and Yes, sent closes it. Where a phone has both WhatsApp apps, Arka opens WhatsApp Business. On
the PC it is as Quote Maker does today. Whether WhatsApp opens the customer's chat by itself or asks him to pick
it is checked on the office phones at the start of the build; either way the PDF and the message go together.

**The cases it covers.**

| Case | What happens |
| --- | --- |
| A usual home | The size, a kit, the price, Preview, Send |
| He wants another make | A tap on the row, then the make and the model |
| The make is not in the list | It is typed and goes out; the office sees it under Typed in quotes |
| He is not sure which battery | He sends the quote to the office with a note |
| On-grid and hybrid, to compare | Add an option, Hybrid with a battery; two quotes, 0124 and 0124-B |
| A change after sending | Revise; Rev 2 goes out, and its message says what changed |
| The customer brings his own structure or wiring | Leave out on that row; the PDF says "By the customer" |
| A quote for his second site | A new lead and a new file; each names the other |
| He comes back next year | The same file: a new option, or a revision |
| No network at the site | The draft is saved on the phone; the number and the sending wait for the network |

**The screens (drawn 26 Nov, note 83).** Nine boards, with one sample all the way: Manoj Tiwari, 5 kW on-grid
sent and revised (option A) and 5 kW hybrid being made (option B), in the makes and sizes of Quote Maker's own list.

| Board | What it shows |
| --- | --- |
| Making a quote, in five steps | The flow in one view, and what makes it flexible: every part three ways, what Arka works out, any hand |
| The quote number | The number piece by piece, one customer's four asks, and where the number shows: the app, the PDF, the file |
| Phone 1: the customer's quotes | The quote file: option A sent as Rev 2 with what changed, option B a draft with what is left, Add an option |
| Phone 2: making the quote | One screen: the customer from the lead, size and type, a kit, the system as the PDF's own table, price and terms, the check and the two buttons |
| Phone 3: picking a part | The picker, for the inverter: what fits, a search, the makes, the models, Not in our list, Office decides |
| Phone 4: preview and send | The PDF, Short or Full, its file name, the message filled in, Send on WhatsApp |
| Phone 5: adding a product | A part typed in a quote becomes a product everyone can pick |
| PC: making the quote | The options as tabs, the builder with the panels' dropdown open on a typed search, the PDF live beside it |
| PC: Settings, Quote Maker, Products | The categories, the makes with their models, Paste a list, Add a make, Typed in quotes, Last changes |

Second round (request R53, note 84): three new boards stand at the top of the page, and the first draft is changed
to match (Office decides gone from the picker and the PC dropdown; Off-grid greyed with "Being built"; the quote
screen's second button is Finish later; the inverter row says Auto; the flow board's boxes; no off-grid option to
add).

| Board | What it shows |
| --- | --- |
| One quote screen, at a visit or not | The two halves of one quote, the two ways in (at a visit, not at a visit), who makes the quote with its due times, no part left to the office, off-grid being built |
| At a visit: End the meeting | The requirement and the photos done, then the quote: make it now, I finish it later (today 7 pm, tomorrow 12 pm, pick a time), or the office makes it |
| Not at a visit: Finish later | I finish it, or the office makes it: due in 24 hours (Fri 4:31 pm), or urgent 6 hours (Fri 1:31 pm) or 2 hours (today 6:31 pm), a note, and who sends it when it is ready |

**What is not in this draft.** Prices by product (his note: later, day by day; the price is typed for now, and
the list is shaped to take a price on each row). Sending by itself through the WhatsApp API (stage 2, section 19).
Jobs.

**The decisions, with their defaults.**

| # | Decision | Default |
| --- | --- | --- |
| 1 | The quote screen is the PDF's own table: one screen for the requirement and the quote | Yes |
| 2 | One quote file for each lead, with options and revisions | Yes |
| 3 | The number: STG/Q/26-27/0124, then -B and Rev 2 | Yes |
| 4 | Quote Maker's R and C letter is left out | Yes; his call |
| 5 | The running number starts again each April | Yes |
| 6 | Products are fed through the four doors, and need no price | Yes |
| 7 | On the PC the PDF is live beside the builder | Yes |
| 8 | One quote screen at a visit or not: the requirement is its top half, a must before End the meeting (request R53) | Yes |
| 9 | His own quote task due today 7 pm by default (tomorrow 12 pm after 5 pm), or a time he picks | Yes |
| 10 | The office's quote due in 24 hours by default; urgent 6 or 2 hours, with a push | Yes |
| 11 | Due times skip closed time: 24 hours is the same time the next working day; urgent hours count office hours | Yes |
| 12 | No part is left to the office: the kit and Arka's rules fill every part, the inverter from the size, the type and the phase | Yes |
| 13 | Off-grid switched off in the quote maker, shown as Being built, until it is built | Yes |

**Needed from him.**

- The starting list of products, in any form: a sheet, a photo of a list, a message.
- Quote Maker's last quote number of this year, or its export file, so that Arka starts above it.
- His word on the screens, and his yes.

**The build, after his yes.** The pieces stay those of sections 18 and 19: Q2a (the product list, the four doors,
the picker), then Q1 with the quote screen of this section (its two halves, Finish later, who makes the quote with
the due times, and End the meeting's quote choice), then Q3 (the PDF, Short or Full, sending). The new numbers come
with Q3. On-grid and hybrid only; off-grid stays switched off.

## 21. Follow-ups that cannot be gamed (proposed 28 Nov, request R58; written down at request R59)

The question (note 85): is the follow-up workflow right, can lazy staff exploit it, what should a follow-up hold,
are two tasks (the quote, the technical survey) enough, and can today's app do it for everyone, Anjali included.

**The verdict.** The shape is right and stays: a call, a WhatsApp or a meeting closes only with a logged outcome,
never a Done tick (`task_done` refuses them); an open lead always keeps a next action (`next_step_required`); the
cadences propose the dates; the office phone's call log counts the tries and catches a talk with no outcome; a
quote or a technical survey closes only by its proof; Needs attention catches a late first call, a follow-up 2
hours late and a Hot lead untouched for a working day. The leak is the date.

**The gaps.**

| Gap | How it gets used | In the code today |
| --- | --- | --- |
| Moving has no limit | "Customer asked" or "My schedule" picked without a call, as often and as far as one likes | `task_move` takes any time ahead with one of four reasons; `tasks.moved` counts the moves, and nothing adds them up per person |
| Late counts from the moved date | Push it every morning and it is never late | `attempt_overdue` is 2 hours past `due_at`, and a move rewrites `due_at` |
| Our silence cools the lead | No talk for 7 days turns Hot into Warm and 21 days into Cold, even when nobody tried; the lead sinks and leaves Needs attention, and neglect looks like "the customer went cold" | `hot_talk_within_days` and `cold_quiet_days` count days with no talk, with or without a try; `hot_quiet` covers Hot leads only |
| A typed call counts like a real one | A typed No answer brings the next try like a real one, and it can be dated 7 days back | `p_details.at` goes up to 7 days back; `verified` false shows as Not verified on the lead and is counted nowhere |
| Not now needs no conversation | Nurture, or a reason such as "Not interested any more", picked on a lead nobody spoke to | `lead_mark_later` and the close reasons check no conversation |

**Five rules on the date.**

1. **A follow-up keeps the day it was due.** The day set by the cadence, by the customer or by a try stays on the
   follow-up, and late counts from it, whatever date the follow-up shows. Example: due Monday, moved by Aryan to
   Tuesday; when Tuesday passes it shows "Late since Monday" in his name and on Anjali's list, and he cannot move
   it again.
2. **Four ways to move**, the same split the visits use (moved by the customer, moved by us):

   | Move | Allowed when | What it does | Counted |
   | --- | --- | --- | --- |
   | The customer asked for a day | Right after a conversation: a Connected call in the call log, a visit, or a chat with the customer logged, in the last 24 hours | A new due day, up to 30 days; later than that is Nurture | Asked 3 times shows as a risk on the lead, not as a mark on the person |
   | My day is full | Once for each follow-up | To the next working day; the due day stays | On the person's scorecard |
   | Waiting on our side | An open quote request, quote task, technical survey or price approval on the lead | No date: the follow-up wakes up when that work is done; when the work is late, its owner is late | No |
   | Not reachable | Never: it is a try, not a move | The person dials; the call log counts the try and the cadence sets the next one | |

   These replace today's four reasons (Customer asked, Not reachable, My schedule, Waiting on a document). Leave
   stays with the backup (leave cover). Passing a follow-up to someone else is not a move: its due day stays, and
   the late days before the hand-over count for the one who held it. Who may pass it on stays as built (reviewed
   28 Nov, request R60, note 88): the CEO and Anjali (Give leads) on the leads they work; an executive keeps his own
   and asks Anjali for help; on the sales team's leads Anjali watches, reminds or gives the whole lead, and never
   changes their follow-ups.
3. **A try counts only when Arka sees it:** a call in the office phone's call log, or a WhatsApp sent from Arka's
   button. A typed No answer, Busy or Switched off is kept as a note and moves no date. A typed conversation (a
   WhatsApp call or chat) still counts, marked Typed, dated at most 24 hours back.
4. **Our silence never cools a lead.** The rating's quiet days count from the last try, so it cools only when we
   tried and the customer did not answer. A lead with no try keeps its rating and shows Late in its owner's name.
5. **Only the customer says Not now; only Arka says Not reachable.** Nurture and the close reasons that quote the
   customer (the groups Price, Competitor, Timing, Interest and Finance) need a conversation in the last 7 days.
   Not reachable comes only when the cadence runs out of tries, as today. Disqualified reasons need their fact, as
   today.

**The escalation ladder.**

| When | What happens |
| --- | --- |
| The due day passes | Late on the owner's My Day and in Needs attention, for the owner, Anjali (who watches the sales team) and the CEO |
| 2 working days late | Anjali gets a rescue call (a help request, as built) and the owner is told; Anjali's own late leads go to the CEO |
| Still nothing | The CEO takes the lead back or gives it to someone, with a reason picked |
| Every week | Spot checks: Arka picks 2 Connected calls or visits of each executive at random; Anjali calls those customers ("Aryan came on Saturday, was everything clear?") and picks Confirmed, Nobody came or called, or Not happy. Anything but Confirmed goes to the CEO. Any log may be checked, so faking stops being safe, and customers feel looked after |
| Every Monday | A scorecard per person: follow-ups done by their due day, moved by us, late, the share of typed logs, first call speed, visits verified, leads closed and why. 15 minutes with the team |

**What a follow-up records:** the outcome (what happened) and the next action (what is next), in picks wherever
possible, because a pick can be counted and checked and a sentence cannot.

- How: call, WhatsApp, visit or office, filled by Arka from the call log or its own buttons.
- Result: Connected, No answer, Busy, Switched off or Wrong number.
- Where the customer stands: a must on a Connected call, and it sets the next action.

  | Pick | Next action Arka sets |
  | --- | --- |
  | Ready to book | Collect the booking (new, below) |
  | Wants a visit | Book the visit |
  | Wants a quote or a new price | The quote, or Revise |
  | Thinking it over | A call on the day they will decide (the day is a must; past 30 days, Nurture) |
  | Waiting on family or money | A call in 2 days, with the risk shown |
  | Comparing other installers | A call the next day, with the risk shown |
  | Call me on a day | That day (moved by the customer) |
  | Not interested | Close with a reason |

  Today's four picks (Wants a visit, Thinking about it, Call me later, Not interested) become these eight.
- Main worry (pick): price, subsidy, loan, roof, trust or timing.
- What we did or promised (pick): sent the quote or the brochure, explained the subsidy, shared a happy customer's
  number, promised a new price.
- One line, optional; a voice note later.

**Tasks: two families.** The leads side already has 14 kinds and the cadences make most of them by themselves; the
quote and the technical survey are the two given by hand.

| Family | Examples | Closes only with |
| --- | --- | --- |
| Conversations | Call, WhatsApp, office meeting, site visit | The outcome, logged |
| Work | Quote, technical survey, visit to assign, price approval | Its proof: the quote sent, the survey filled, the executive set, the approval |

- **One new kind: Collect the booking.** The customer said yes but pays later. A day and a place, due within 3
  days, closed only by the booking amount with its receipt; it also takes photos of the papers the quote's last page
  names, which go into the job's documents (section 22).
- **No free tasks.** A "do this by Friday" task with a tick is a free follow-up with another name.

**The numbers** (Settings, Sales; starting points):

| What | Default |
| --- | --- |
| A conversation before "the customer asked" | 24 hours |
| The furthest day the customer can set | 30 days, then Nurture |
| My day is full | The next working day, once for each follow-up |
| A typed log dated back | 24 hours at most (today 7 days) |
| A conversation before Not now or a customer reason | 7 days |
| A rescue call | 2 working days late |
| Spot checks | 2 a week for each executive (a switch) |
| Collect the booking | Due within 3 days |
| Customer asks before a risk shows | 3 |

**Can today's app do it?** About 70 percent: one log with an outcome, a next action always, the cadences, proof
from the call log, tasks closed by their proof, Needs attention. Missing: the rules on the date and the view of
each person. One build, mostly database rules, plus the move sheet, the eight picks, Collect the booking, spot
checks and the scorecard. Jobs untouched; old phones keep working. The same rules hold for everyone, Anjali
included: her calls are in her own phone's call log, so her tries count while she types on the tablet; new for her
are the rescue calls and the spot checks.

**For the thread that builds it.**

- Tasks gain the day it was due (set by the cadence, the customer or a try, never by a move) and the kind of each
  move; `task_move` takes the move kind as a new last parameter with a default, so old phones keep working.
- `lead_log`: a typed try moves no date; a typed line is dated at most 24 hours back; the customer's day needs a
  conversation in the last 24 hours; Nurture and the customer reasons need one in the last 7 days.
- `private.lead_refresh`: the quiet days count from the last try.
- Needs attention gains late from the due day, moved and still not done, and the rescue; a spot checks table; a
  scorecard function for the CEO and the watchers; the eight picks in `lead_next_proposal`; Collect the booking as
  a lead task kind that only `lead_mark_won` closes.
- It depends on the device health of section 22 (row 2): late waits while a phone is out of sync.

**Where a person cannot be checked, Arka counts instead of blocking.** If logging gets painful, people stop logging
and Arka goes blind; so the rules are hard only where Arka sees proof (the call log, the visit's place and code)
and are only counted where it cannot (WhatsApp, typed logs).

## 22. Gaps found walking the workflow (proposed 28 Nov, request R59)

The question (note 86): what else this workflow needs, seen as a user of Arka, from the likely situations of using
it. Walked role by role (Anjali, an executive, the CEO, the technician) against the code on `main` at 5170eda.

| # | Situation (how often) | What Arka does today | The fix | When |
| --- | --- | --- | --- | --- |
| 1 | A customer replies on WhatsApp at 9 pm (daily) | Arka cannot see WhatsApp; the reply waits until someone opens that chat, and the follow-up stays due days later | Share to Arka for chats: a message shared from WhatsApp lands on the lead as a chat from the customer and asks for the next action (Share to Arka takes only a location today). Later the WhatsApp Business API with one shared inbox | With section 21 |
| 2 | A phone stops sending its call log after a battery saver, a permission change or an update (weekly, on some phones) | Nothing shows it; its tries and talks go missing, and under section 21 an honest person would look late | Device health: each phone's last call log sync and its permissions, on People for the CEO, and a strip on the phone when it is behind; late waits while a phone is out of sync | With section 21 |
| 3 | The CEO is away for a day or more (monthly) | Every office quote request still goes to him (the desk is the first active holder, the CEO first); leave cover takes only calls and WhatsApps; quotes stall, and every follow-up waiting on a quote stalls with them | A backup for the Quote desk in Settings; a request not picked up in half its due time goes to the backup; leave cover takes quote requests too | With section 21 |
| 4 | A quote goes out at a typed price far below what works (any day, unnoticed) | No floor: until the kit prices come, any price can be typed and sent | A floor per kW by type (on-grid, hybrid) and size band in Settings; below it, the CEO's OK in one tap before Send; the CEO sees every quote under the floor | Next |
| 5 | A quote with no subsidy, like the 10 kW quote of 27 Nov: a home connection with non-DCR panels (weekly) | Non-DCR panels already switch the subsidy off by themselves, but the PDF's steps page still says "We register your home on the PM Surya Ghar portal" and the full quote ticks "PM Surya Ghar registration" | With no subsidy, that step becomes the net meter application to Torrent or DVVNL (unless his no-subsidy jobs still go through the portal). No tariff question at the first call. A true commercial connection (a shop, a school, a factory) is set from the bill at the meeting: the commercial tariff for the savings and the customer's GSTIN on the quote. Corrected 28 Nov (request R60, note 87) | Next |
| 6 | A Meta campaign brings 40 leads in a morning (weekly, once ads run) | Each late first call is its own row in Needs attention, and leads are given one at a time | An overflow line ("23 new leads waiting, the oldest 2 hours") for Anjali and the CEO, and Give many: pick leads and give their first calls to an executive in one go. The instant WhatsApp greeting (Make.com, waiting on him) buys time | Next |
| 7 | Husband and son enquire from two numbers (monthly) | The duplicate check matches the phone only, so one house gets two leads, and maybe two executives | A duplicate hint by address and pin (the same house within about 50 m, or the same address words) at Add a lead and at the first call | Next |
| 8 | The customer is thinking it over after the quote (daily) | The follow-ups come on the right days, but nothing says what to say or send, so most become "just checking" calls | A playbook: each cadence step carries what to say and a saved WhatsApp message (day 1, walk through the quote; day 3, a happy customer near them; day 7, the subsidy or the loan worked out for him; day 15, the last days of the price) | Next |
| 9 | The customer wants to see a running plant first (weekly) | Nothing; it is arranged outside Arka | Nearby installs on the lead page (ST Green's installed sites near the lead's pin, once Jobs hold real ones) and Visit a running plant as a next action | Later |
| 10 | A lead is lost on price, or the plan is postponed (weekly) | Lost stays lost unless the customer comes back | A win-back call 60 to 90 days later for those reasons | Later |
| 11 | Meta keeps sending leads that never answer (daily, once ads run) | Lead quality by source waits for the dashboards | Each Meta lead's outcome (junk, Connected, visit, booked) sent back to Meta, so the ads learn who books | Later |

- **Collect the booking takes the papers** (section 21): when the customer says yes, the executive photographs the
  papers the quote's last page names, with the booking amount and its receipt; they go into the job's documents,
  so the registration does not wait on papers chased after the booking.
- **Already covered, checked in the code:** someone who leaves (archiving hands every open lead, task, visit and
  check to one person, `staff_archive`); leave (the backup covers calls and WhatsApps due today); a faked visit (the
  code, the place, the photo; a meeting left open closes at 8:30 pm); no network at a site (the quote draft is kept
  on the phone).
- **A decision to revisit, only with his yes:** a lead an executive brings himself (a neighbour, a referral) goes to
  Anjali, and he cannot see it until she gives it back (new leads land with Anjali only, decided 2 to 11 Nov). The
  risk: such leads are kept off Arka, on the executive's own WhatsApp. The option: a lead added by an executive stays
  his, marked as his own, and Anjali sees it.
- **On his side:** the WhatsApp Business number with Meta's verification (waiting since 22 Oct) unlocks the
  customer's code at a visit, the instant greeting, quotes sent by themselves with delivered and read, and one shared
  inbox, which closes row 1 for good.
- **The order, if he says yes:** rows 1 to 3 and Collect the booking with the papers go into the build of section 21,
  because its rules depend on them; rows 4 to 8 next; rows 9 to 11 later.

## 23. Less on the screens, and a next action that cannot be gamed (proposed 29 Nov, request R69)

His photos of Build 20 (notes 93 to 95): the lead card says "Anjali's · Lead given by Shravan (CEO)"; the Leads list
cuts the customer's name, sometimes to nothing; the filters on Aryan's day run into each other; the descriptions on
lists read like reports. And: the person picks the next action, so can it be gamed?

**Part A. Less clutter.** The rule: a row says who and what in one line and when in a word; everything else is on the
lead page. What Arka writes on a list is a short label, never a sentence.

| Where | Today | Proposed |
| --- | --- | --- |
| Leads list, line 1 | The name, the rating word and "Aryan, 27 days late" share the line; the name is cut | The name first and whole (cut only past about 22 letters); the rating as its small picture only; on the right the due in a word or two: "11:00", "Tomorrow", "2d late" |
| Leads list, line 2 | "with Aryan · Call · Spoke about the bill ...", the pay way | The next action in 2 to 4 words ("First call", "Make the quote", "Visit Sat 11:00"); the owner's initials only when the list shows several people's leads. The last note and the pay way move to the lead page (changes decision 81) |
| Lead page, next action card | "Call Pooja: understand what they want", "Anjali's · Lead given by Shravan (CEO)", "Set another time or type" | "Call Pooja", one short purpose line, the due chip; whose only when it is not yours; how it came (given by, the plan's step) goes to Activity; no caption under Change |
| My Day filters | Six filters in one bar; the counts run into the words | Chips that scroll sideways ("Calls 2"), only the kinds with something in them; the summary card says "14 to do · 14 late" (the counts are on the chips) |
| My Day rows | The task title as a sentence; "Was due Wed 28 Oct, 3:00 pm, 32 days late" | The customer's name as the title; the action in words under it; "32d late" (the date on tap) |
| Help requests | "From Aryan", the old 5 dots, the area, the pay way, the message as a quote | The name whole; Arka's rescue calls as a tag, "Rescue · 2d late", from Arka and not from the owner; a person's own message in two lines at most |
| Reasons Arka writes on tasks | Sentences ("Thinking it over: the next call Tue, in office hours") | Labels from a fixed list: "Customer asked", "Try 2 of 6", "After the quote, 2 of 4", "Decides today", "Rescue"; the sentence shows only in the sheet where the person picks |
| Names | "Shravan (CEO)" | "Shravan"; the role stays on People |

While testing: the demo story was loaded a month ago, so most leads are about 27 days late; the workflow "Load demo
data" makes the dates fresh but deletes the demo leads with what was tried on them. The Jobs sample tasks fill My Day
while Jobs are on hold: hide job tasks from My Day until Jobs go live, or keep them.

A bug of Build 20 (note 95): the first rescue run caught up on every follow-up late in the last 30 days and put 8
rescue calls on Anjali's day at once, each "from" the owner. Fix: only follow-ups that turned 2 working days late
in the last 2 days, at most 3 rescue calls a day for each owner (the rest stay in Needs attention), sent from Arka.

**Part B. The next action.** After every log, and with Change on the card, the person picks the next action's type,
its time and, with Give leads, the person. Build 18 guards the date. Read against the code, five ways round it
remain:

| # | How it gets used | Fix |
| --- | --- | --- |
| 1 | Change swaps the type (a call to a WhatsApp tomorrow, back to a call the next day): each swap closes the old follow-up and starts a fresh one, so it is never late and nobody calls | A replacement keeps the day the old one was due and counts as a move by us (once, to the next working day). A fresh day comes only from an outcome Arka saw or a day the customer gave |
| 2 | "WhatsApp sent" logged by hand, the next WhatsApp tomorrow, every day | A WhatsApp counts only when sent from Arka's button; after 2 WhatsApps in a row with no call try, the next action is a call (anything else needs a talk) |
| 3 | A typed site visit or office visit counts as a talk with the customer, which unlocks the customer's day (up to 30 days) and Not now | A site visit counts only through the visit flow (I have reached, the place, the code); an office visit only when the person was checked in at the office that day; typed ones are notes |
| 4 | A WhatsApp call, or the customer's WhatsApp, typed in counts as a talk: Arka cannot see WhatsApp | Still counted, marked Typed: it unlocks the customer's day but not Not now or Lost; typed talks are spot checked first and show as the typed share on the scorecard. The WhatsApp Business API closes it for good |
| 5 | A 3 second call from the call log logged as Connected | Shorter than the minimum talk time in Settings (20 seconds), a call is a try, never Connected |

The rule behind them: the plan decides what kind of action comes next, the person decides when within the limits,
and anything else is a move, and counted.

**His decisions:** list rows without the pay way and the last note (decision 81); the rating as a picture only on
lists; job tasks off My Day while Jobs are on hold; reload the demo data; typed talks unlock the customer's day but
not Not now. With his yes it goes into the next build with rows 1 to 3 of section 22.

## 24. The next action, redesigned: Arka plans, people report (proposed 29 Nov, request R70)

He said yes to section 23 and asked for a better solution for the next action, more UX work, and a simpler way than
Help for an executive to pass a lead to Anjali (note 96). This takes the place of section 23, Part B.

**The idea.** The person never designs the next action; they report what happened, and Arka puts the next step in
place. Their only levers are the honest ones: the customer's own day after a talk, "my day is full" once, handing the
lead back, or closing it with a reason. With nothing to pick, there is nothing to game, and less to tap.

| Moment | Today | Proposed |
| --- | --- | --- |
| A call from Arka, no answer | The outcome sheet: No answer, a next action, Save | No sheet: Arka logs the try from the call log and sets the next try; a strip says "No answer. Next try 3 pm", with Undo |
| A call from Arka, Connected | The outcome sheet with the eight picks and a Next follow-up to change | One sheet: where the customer stands (the eight picks, a must); the next step appears under it, already set; a day is asked only when the customer gave one (the day they decide, Call me on a day, the visit, Collect the booking). Talked about and a note stay optional |
| WhatsApp | A next action type of its own | Never a next action. Each step carries its messages (the playbook, section 22 row 8: send the quote again, a happy customer near them); a WhatsApp sent from Arka's button is a touch, and never stands in for a call |
| The lead card | Call now and Change (any type, any time, reasons) | The step's own button (Call now, Book the visit, Make the quote, Collect the booking) and "Can't today" |
| Can't today | (the Next action sheet) | Three choices: "The customer asked for another day" (only after a talk Arka saw in the last 24 hours, else the button says Call first and dials); "My day is full" (tomorrow, once); "Hand back to Anjali". Not reachable is not here: Call now is the try |
| The type of step | Picked by the person | Set by the plan from the stage and where the customer stands; another type only for the CEO (leads.all), counted |

**The rules in the database** (so no phone or old app gets round them): lead_log takes as the next action only the
plan's step, or the customer's day after a talk; a call under the minimum talk time (Settings, 20 seconds) is a try,
never Connected; a site visit is a talk only through the visit flow (I have reached, the place, the code); an office
visit only when the person was checked in at the office that day; a typed talk (a WhatsApp call, the customer's
WhatsApp) sets the customer's day but cannot close the lead (Not now, Lost), and is spot checked first. Late clears
only by doing the step, the customer's day, "my day is full" once, or handing back.

**Hand back, in place of Help.** The word Help goes; three plain actions:

| Who | Action | What happens |
| --- | --- | --- |
| The executive | Hand back to Anjali, with why (can't reach them, the customer wants someone else, language, too far, too busy) and how: "Take it" or "Try once" | Take it: the lead is Anjali's at once, at the top of her Handed back list with the reason; his follow-ups on it close. Try once: she makes one round of calls and the lead stays his; what she gets comes back to him as his next step. Counted on the scorecard |
| Anjali | Take back, on a team lead 2 working days late | Her list "Late with the team" shows them with Take back and Remind; this replaces the rescue help requests (and the 8 at once of note 95) |
| Anjali and the CEO | Give | As today |

## 25. After the visit: the feedback call, one owner, cover calls (proposed 1 Dec, request R86; approved and locked 1 Dec, 10:56 pm, request R87)

He asked (notes 134, 135 and 138): after a visit Anjali calls the customer; should the executive and Anjali then
both work the lead, each reading the other's follow-ups, or should she call only sometimes; and he is not satisfied
with asking Anjali to call and getting the lead back (Hand back with Take it and Try once, section 24). This section
is the answer. It takes the place of the weekly spot checks of section 21 and of Hand back in section 24.

**Approved and locked on 1 Dec at 10:56 pm (request R87): "I say yes to all"**, with one change (after 4 pm the call
is due by 1 pm the next working day, not 12 pm) and one rule ("no AI slop in the UI cluttering it": On the screens,
below). Nothing is built yet: it is built when he says so (only design since request R74).

**What each idea is worth**

| Idea | What it gives | What it risks | Verdict |
| --- | --- | --- | --- |
| A call after every visit | The customer hears from the office within a day; a concern is found while it can still be answered; the visit is confirmed (the customer's code of section 5 waits for the WhatsApp number); the customer's own view stands beside the executive's | It feels like policing, or like a second sales call, if it is long or sells | Yes: every completed meeting, under 2 minutes, no selling |
| A call only sometimes (the spot checks of today) | Less work | It serves the audit only: most customers never hear from the office, and people learn that most visits are not checked | No. The number is small enough to call everyone (the cost, below) |
| Both work the lead | A second person knows the customer | Two owners is no owner: each waits for the other, or both call; the customer hears two voices on price; Anjali's day fills with old leads while new leads wait, and speed on a new lead is what she is there for | Not as the default. One owner; the other covers on set triggers |
| Hand back with Take it or Try once (built) | A way out for a stuck executive | Two people and four steps (ask, take, call, return) for one phone call; the lead changes hands and comes back, and in between nobody is sure who holds it; Take it lets a hard lead be dropped | Replace: a cover call, and a separate Give up the lead |

**Part 1. Visit feedback.** A task of Anjali's, under her calls, made by Arka when a meeting ends.

- For every meeting that ended, Verified or Not verified. Not for a technical survey, and not when the meeting ended
  in a booking. One per visit.
- Due the same working day when the meeting ended before 4 pm, otherwise by 1 pm the next working day (his change,
  request R87).
- What to ask is three lines, shown only on a tap (What to ask), never on the row: thank them for their time; was the
  system and the price explained clearly; is anything holding them back. She gives no price, discount or date:
  "Aryan will call you about that" and the concern is logged.
- She picks one result:

| Result | What Arka does |
| --- | --- |
| Went well | One line in Activity. Nothing else: the executive goes on |
| Has a concern (Price, Trust, Loan or money, Family to decide, Technical, Other; one line) | The concern is pinned on the lead's first card for the executive, and his next follow-up is due the next working day at the latest. Still open after 2 working days: on the CEO's Needs attention. A Connected talk after it closes it |
| Visit did not happen | To the CEO only, on Needs attention; the visit is marked Disputed. The executive sees nothing until the CEO decides, and the scorecard counts it only then |
| No answer | A try. After 3 tries in 2 working days the task closes as Not reached |

- Two views. Where the executive's pick and the customer's words differ, the lead shows both: "Aryan: thinking it
  over" and "To the office: the price is high". That gap is the most useful thing the call gives.
- The weekly spot checks stop for visits. They stay only for typed talks (a WhatsApp call typed in, section 24), at
  most 2 a week for each executive.

**Part 2. One owner, and the brief.** After the feedback call the lead is the executive's alone. What lets anyone
pick it up cold is not a second owner but the record:

- The brief: two lines at the top of the lead, put together by Arka from what the calls already collect (section 21:
  where the customer stands, the main worry, what we did or promised, the next step). "Comparing installers. Concern:
  price. Promised: a quote with ZAM. Next: Aryan calls Thu." Nobody writes it.
- Talked today: before anyone calls a customer whom someone else reached today, the call sheet says "Aryan spoke to
  him at 11:20: thinking it over", with Call anyway.

**Part 3. The cover call, in place of Try once, Take back and Remind.** One call by Anjali on an executive's lead.
The lead never changes hands; nobody accepts and nobody gives back.

| It starts | When | Limit |
| --- | --- | --- |
| By itself | A follow-up is 2 working days late (today's Late with the team) | 3 a day for each executive; the rest stay on Needs attention |
| By itself | The executive is on leave (leave cover, as built) | His due follow-ups of those days |
| Asked by the executive | "Ask for a cover call" under Can't today, with why (At a site all day, Does not pick up my calls, Asked for the office) and by when | 2 open at a time for each executive |

She calls with the brief on top and reports where the customer stands, like any call. The result and the next step
go back to the executive by themselves. The scorecard counts covers asked and covers caused by being late.

**Part 4. Give up the lead, in place of Take it.** Rare and on purpose: the executive gives the lead up with a reason
(Too far, The customer wants someone else, On long leave). It goes to Anjali's To assign list; she gives it to
another executive or keeps it. The CEO sees each one.

**What it costs Anjali (an estimate).** Arka does not count visits yet. From 300 to 500 leads a month, if one lead in
four or five gets a visit, that is 3 to 5 feedback calls a working day of 2 to 3 minutes each; with the cover calls,
about half an hour a day. The scorecard will show the real numbers.

**Later, not now: the pair model.** The telecaller makes every phone follow-up and the executives only visit and
close. It is the usual split of inside sales and field sales. At this lead count it needs a second telecaller and a
price list she can quote from (piece Q4), so it waits.

**The decisions, taken on 1 Dec (request R87): each default stands, with his change to the second**

| # | Decision | Default |
| --- | --- | --- |
| 1 | A feedback call after every completed meeting, or a sample | Every meeting |
| 2 | When it is due | The same day before 4 pm, else 1 pm the next working day (his change) |
| 3 | Who sees Visit did not happen | The CEO only, until he decides |
| 4 | Hand back becomes Ask for a cover call and Give up the lead | Yes |
| 5 | The limits | 3 covers a day by themselves and 2 asked, for each executive |
| 6 | Spot checks | Only for typed talks, 2 a week |

**On the screens (his rule, request R87: nothing that clutters).**

- A row is one line: the customer's name and a fixed short label. The labels: Visit feedback, Cover call, Concern:
  price (the kind only), Disputed, On leave. Arka writes no sentence on a row.
- The brief is the only prose, two lines at most, and only on the lead's page, never on a list.
- The results are tiles with one or two words (Went well, Has a concern, Did not happen, No answer). A note is
  asked only for a concern.
- Reasons are picks, not typed. No helper text under a button; what a thing does is said once, in What is new.

**The build, when he says so.** The rules in the database, as always: a task kind for the feedback call, made when
a meeting ends, with its results; the concern on the lead; the brief as a function over fields that exist; the cover
call as a task kind. Old phones keep working: `lead_hand_back` keeps its signature, Try once makes a cover call and
Take it gives the lead up. The numbers above are settings in Settings, Sales.

## 26. One talk, one entry: the follow-up record and the lead page (proposed 3 Dec, request R93)

He tested Build 20 and said (notes 159 and 160): the follow-up options are not clear, some are on the top of the
lead page and some in the Activity; what is logged splits into two; on the phone the top of the lead page is
cluttered, with a message of what to do right under the name; rework the screens and the follow-up record, as a
solution or a design, with no code yet. This section is the answer. **Proposed, not approved. No code.** The boards
are in `design/new-look/followup/` (drawn by `design/new-look/leads/gen/b_followup.py`): `LeadPageCompare` (today
beside proposed), `LeadPage2` (the proposed page) and `LogSheet` (the one sheet, in four frames).

**What was found in Build 20**

| What | Today |
| --- | --- |
| One talk is recorded in three places | The pick (where the customer stands) and the concern go to the lines under the name and under the buttons. The typed words go to the Activity, as a grey box under a title. The next step goes to the Next action card. No one place shows the whole talk |
| A follow-up is answered from five places | Call (the row of four), Call now, Can't today, Log, and the menu (Give up the lead, Close). Three different sheets record it: How did the call go, Log what happened, Can't today, each asking other things in another order |
| The lead page repeats itself | On the phone the same facts stand in up to six places before the Activity: two lines under the name, the chips, the Next action card, four lines under its buttons (Last contact, the executive's view, To the office, Waiting on), Progress with To win, and Why Hot. The Activity starts a screen and a half down (its tabs at 1308 px, on a screen 844 px high) |
| The form is long and still has no place for the two things he asks of a remark | After a call: 6 results, 8 rows, 6 chips and free text. The concern and what we promised are not asked as such, so they come only when someone types them well |

**The answer in one line.** One talk is one entry with the same four parts, made by taps and written as one
sentence by Arka; it is recorded from one button and read in one place.

**Part 1. The entry.** The four parts of the remark he asked his staff to write (request R91), as fields:

| Part | How it is filled | In the sentence |
| --- | --- | --- |
| Where the customer stands | One of the eight picks of section 21, unchanged: ready to book, wants a visit, wants a quote or a new price, thinking it over, waiting on family or money, comparing installers, call me on a day, not interested | "Comparing installers." |
| Concern | One pick from one list for the whole app, the list the feedback call has since Build 20 with two added: None, Price, Loan or money, Family to decide, Papers (the bill's name, the registry, the load), Technical, Trust, Other | "Concern: price." |
| Promised | One pick: Nothing, The quote, A new price, The documents list, An answer, A visit; and a few words if needed ("with ZAM") | "Promised: quote with ZAM." |
| Next action | Set by Arka's plan from the pick, as today (sections 21 and 24): who, what and when. Changed only inside those rules | "Next: Aryan calls Thu." |

- Arka writes the sentence: "Comparing installers. Concern: price. Promised: quote with ZAM. Next: Aryan calls
  Thu." The same words from every person, whatever they speak. Nobody has to type to leave a good remark.
- One line may be typed, "In the customer's words", and it is never a must. The guide of note 153 opens from How to
  write, beside that line. The four fields are the template, so the Template button of note 152 is not needed.
- How the talk happened comes from what Arka saw (a call in the call log, with its minutes and its tick), else it
  is picked: Call, WhatsApp, At the office, At the site. What counts as a talk stays as sections 21 and 24 say.
- A promise is kept track of. Arka ticks it when it sees the thing done: the quote sent, the documents list sent on
  WhatsApp from Arka, the visit booked, the call with the answer made. Until then it reads "not sent yet" in amber
  on the lead. Not done by the end of the next working day, it is also a row on Needs attention.

**Part 2. One button: Log.** The Next action card has two buttons and no more.

| Button | What it does |
| --- | --- |
| The action itself | Call now for a call. For a visit Start the trip, only for the visit's own executive (note 155). For a quote, Make the quote |
| Log | Opens one sheet, for everything else about the follow-up |

The sheet asks first what happened, as three tiles and one link:

| Choice | Then |
| --- | --- |
| Talked | The four parts on one sheet: three taps and Save. A box, Saves as, shows the sentence before it is saved |
| No answer | For a try Arka could not see. Saved as a note; it moves nothing (section 21). A call made from Arka that nobody answered logs itself with no sheet, as today (section 24) |
| Not today | The honest choices of Can't today, unchanged (sections 24 and 25): the customer asked for another day; my day is full; waiting on our side; ask for a cover call |
| Note only (a link) | One line, for something that is not a talk |

- After a call from Arka that connected, the same sheet opens by itself on Talked, with the call's minutes.
- The first call keeps its form (section 12): it ends with the same four parts.
- Give up the lead and Close the lead stay in the menu: they are rare.
- Gone from the page: the Call tile, the Log tile, Can't today as a button of its own, and the two forms that asked
  different things.

**Part 3. The lead page on the phone.** Top to bottom, and nothing else above the Activity:

| Block | What it holds |
| --- | --- |
| The name | The ring, the name with the rating's picture beside it, and one quiet line: the lead code, the area, the size. Whose lead it is shows only when it is not yours. Nothing under the name says what to do |
| Next action | What and when in two lines, and the two buttons of Part 2. Whose move it is stands in its label |
| Where it stands | The newest entry: when, who, how (with the call log's tick), then where the customer stands, the concern and what we promised with its tick. The customer's words as one quiet line. What the office heard on the feedback call (section 25) is one amber line in the same card |
| Actions | One small row with the other three of Call, WhatsApp, Visit and Quote, so that no action stands on the page twice (with a call as the next action: WhatsApp, Visit, Quote) |
| Progress | One strip of the four parts with their ticks. A tap opens the Progress card as it is today |
| Activity | Starts on the first screen: its tabs at 630 px on the board, 1308 px today |

What moves, and where:

| Today | Proposed |
| --- | --- |
| Two lines under the name (the brief) | The card Where it stands, and the Next action card. The brief is those two cards |
| The chips: how they pay, the rating, with whom | The rating's picture beside the name; with whom in the Next action label; how they pay in Details |
| Last contact, the executive's view, To the office, Waiting on | The card Where it stands |
| "Follow-up 2 of 4 after the quote" | The Log sheet, beside the next action Arka sets |
| Progress, four tall rows; To win | One strip that opens the card; To win goes (the concern and the promise say it) |
| Why Hot, a card | Opens from the rating's picture |

On the PC the same blocks: Next action and Where it stands above the Activity on the left, the facts on the right;
the Log sheet is a centred dialog.

**Part 4. The Activity.** One row for one entry.

- The row's head: how (Call, 6 min, the call log's tick), who and when. Under it the sentence. The customer's words,
  when typed, as one quiet line in the same row. No grey box, and no second row for the next action it set.
- The lines Arka writes for itself (Details updated, Stage, Next action moved) show only under Changes.
- A day's unanswered tries stay folded into one line, as today.
- The four filter chips become one Filter link beside the first day.
- Entries made before this build stay as they are.

**What does not change.** Every rule of sections 21, 23, 24 and 25: the eight picks, what counts as a talk, the
three ways to move, the plan deciding the next action, the feedback call, cover calls and Give up the lead. The rows
of My Day and of the Leads list. Who sees what.

**The build, when he says so.** One build, the rules in the database as always, and old phones keep working (no
function changes its signature: the new fields go inside the details that `lead_log` already takes).

- The Activity line of a talk holds the whole entry: the pick it has today, and new, the concern, the promise and
  the next action it set (the task, who, what, when).
- The promise's tick is worked out by the database from what Arka sees; an open promise past its day is a row of
  Needs attention.
- The brief and the lines under the buttons are replaced by one read of the newest entry.
- The three sheets become one. The lead page on the phone and the PC, and the Activity row, to their boards, with
  screenshot tests.
- The concern list becomes one list (the feedback call's, with None and Papers), changeable in Settings, Sales.

**The decisions, with their defaults**

| # | Decision | Default |
| --- | --- | --- |
| 1 | The one button's name | Log (the word the app has). Not Update: Updates is the page of app versions |
| 2 | The concern list | None, Price, Loan or money, Family to decide, Papers, Technical, Trust, Other |
| 3 | The promises | Nothing, The quote, A new price, The documents list, An answer, A visit |
| 4 | A promise not kept | Amber on the lead until it is done; after the next working day also a row on Needs attention |
| 5 | Progress on the phone | One strip that opens the card (it changes a board locked on 24 Nov); To win goes; Why Hot opens from the rating |
| 6 | The Template button of note 152 | Not built: the four fields are the template. The guide of note 153 stays, for the one typed line |
