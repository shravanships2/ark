# Arka: leads, visits, quotes and the technical survey (the solution)

The answer to request R25 of 24 Nov 2026, approved and locked by Bharat the same day (request R26). No
code is written yet: the leads are built first (Step 1), then the quotes and the technical survey (Step 2).

- Status: **Approved and locked, all of it.** Sections 1 to 10 on 24 Nov 2026, 3:58 pm (request R26),
  with the defaults of section 10. Sections 11 to 14 on 24 Nov, 4:23 pm (request R28): "yes to all".
  Anything new after this is proposed first, in a few lines with the reason, and built only after his yes.
  **Section 15 (site photos at the meeting, request R29) is proposed and waits for his yes.**
- Master copy: `docs/leads-visits-quotes.md` in the repository `shravanships2/ark`. The claude.ai project
  holds the same text as `claude/arka-leads-visits-quotes.md`.
- The requirements as he gave them are notes 50 to 60 in `docs/testing-notes.md`.
- Jobs are on hold since 24 Nov and are not part of this (see `docs/PLAN.md`, section 4).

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
- **Emojis** stay out of Arka's own screens: they look different on Android and on Windows, so the app
  would not look the same on the phone and the PC. They are used in the WhatsApp messages Arka sends to
  customers, where they read as friendly.

## 15. Site photos at the meeting (proposed 24 Nov, request R29, waiting for Bharat's yes)

**The problem.** At the site the executive should photograph the roof. Most customers allow it; some only
want the price. An executive who forgets, or does not bother, can say "the customer did not allow".

**Today.** The survey page takes photos in six groups, but nothing makes the executive open it, and a
photo can come from anywhere.

**New: photos are a step of the meeting, and skipping them is never free.**

| Rule | How it works |
| --- | --- |
| A fixed small set | House front (1), the roof (at least 2, from two corners), the meter with the main board (1). The bill photo as today. The other groups (shade, inverter place, earthing) stay optional and belong to the technical survey |
| Only Arka's camera | No picking from the gallery. Each photo carries its time and place, and is taken only inside the meeting and near the site's pin. An old photo, or one taken later somewhere else, cannot be used |
| The meeting cannot end without an answer | End the meeting stays closed until the set is complete or the executive picks "Roof not seen" with its reason. The meeting screen and the visit bar show the count ("Roof photos 1 of 2"), so forgetting is not possible |
| "Roof not seen" has honest reasons | The customer wants the price first; The roof is locked or cannot be reached; Not safe today (rain, dark); **I could not take them** (ours, not the customer's). The house front photo is still a must, because it is always possible |
| The customer hears about it | When the reason is the customer's, the next call by the telecaller asks one question that Arka puts on her screen: "Did our executive see your roof?". Later the WhatsApp message after the visit says it too ("We could not see your roof today"). A false reason is found out by a second person |
| The lead shows it | Progress says "Site visit: done, roof not seen". A quote made from it is marked "Estimate, roof not seen". Arka makes one task: go back for the photos, or ask for a technical survey |
| No booking without a roof seen | Won needs the roof photos or a done technical survey. The CEO can let one through with a reason |
| The CEO sees the pattern | One list with the Not verified visits: for each executive, visits done and roof not seen, this month ("Aryan 1 of 14, Gaurav 6 of 12"). Above 20% of an executive's visits in a month it shows in Needs attention (the number is in Settings) |

Why this stops the misuse: the easy lie ("the customer refused") is checked with the customer by someone
else, costs the executive a second trip or a technical survey, holds back his booking, and shows as his
own number to the CEO. The honest "I could not take them" costs the same trip and nothing more, so there
is no reason to lie.

Photos are made small (about 300 KB each) and go where the survey photos go today. With many visits a
month they need the Drive connection, which is waiting on Bharat.

Decisions, each with a default:

| # | Decision | Default |
| --- | --- | --- |
| 1 | The set that is a must | House front 1, roof 2, meter and main board 1 |
| 2 | No booking without a roof seen | Yes; the CEO can let one through with a reason |
| 3 | The telecaller's check question on the next call | Yes, only when the reason was the customer's |
| 4 | When the CEO is alerted | Roof not seen on more than 20% of an executive's visits in a month |
