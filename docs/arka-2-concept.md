# Arka 2: a smarter workflow on the same engine (proposed 29 Nov, requests R70 and R71)

He asked (R70, made clear at R71): if we started again with everything learned, how would the process itself be
smarter and more efficient, for leads, the CRM, quotes and attendance (Jobs on hold)? The look stays Sunlit. This is
about the workflow, not the screens.

## Where today's flow loses time

1. **The visit comes first.** An executive travels to find out what a bill photo already says: the size, the load,
   the name, the DISCOM, home or business. Many visits go to leads who were never going to buy: rented, a low bill,
   only asking, the decider away.
2. **The quote comes late.** It waits for the visit, and often for the office queue; meanwhile the customer collects
   other quotes.
3. **People chase, the customer waits.** Every step is a call: confirm the visit, ask for the bill, the documents,
   "just checking". The customer cannot move on their own.
4. **Follow-ups go by the calendar** (day 1, 3, 7), not by what the customer does.
5. **Problems surface after the booking:** a name on the bill that differs from Aadhaar, a load enhancement, a loan
   the bank refuses. The job then stalls.
6. **Attendance measures the office, not the work.** A field day is judged by a 10 am selfie.

## The new flow: estimate first, visit to close, the customer acts on WhatsApp, Arka chases

| Stage | Today | Arka 2 |
| --- | --- | --- |
| 1. Enquiry | Lands with Anjali; she calls and types the first call form | At once a WhatsApp: the greeting, "send your latest bill", three quick questions (own house, who decides, when). Anjali calls within 5 minutes with the answers already in |
| 2. Qualify | From what the customer says on the call | From the bill: Arka reads the consumer number, name, sanctioned load, category, units and DISCOM; works out the size; flags early a rented house, a low bill, a name mismatch, a load enhancement, a business connection |
| 3. Estimate | After the visit, or "estimate, roof not seen" | Within the hour, before any visit: the size, the price band, the subsidy, the net cost, the EMI and the savings, sent on WhatsApp; the roof looked at on the satellite map from the shared location, or in three photos the customer sends |
| 4. Visit | Booked early; many wasted; confirmed by a call | Only for a customer who accepts the estimate in principle, with the decider there. Slots offered by area, so each executive's day is one route; the customer confirms on WhatsApp. The visit closes: the final quote at the site, the booking amount by a UPI link |
| 5. Follow-up | Fixed days | By signals: the quote opened again, the decision day, salary day for "family or money", the price about to expire, a neighbour installed nearby. Each worry gets its own message: the subsidy explained, the EMI, a happy customer near them, what to check when comparing quotes |
| 6. Booking | The token and its receipt; the papers chased after | One booking link: the amount by UPI (the receipt by itself), the documents sent on WhatsApp, the name and the load checked against Aadhaar and the bill, the loan pre-checked, the portal registration the same day. The job starts with complete papers |

**The people.** Anjali becomes inside sales: she qualifies, sends the estimate, books the visits that can close, and
nurtures. The executives close: they visit only qualified customers who have the estimate. The CEO handles the
exceptions (a non-standard quote, a discount above the limit). Akansha takes over at the booking. Fewer hand-offs,
each with a clear end.

**Attendance by the day's plan.** A field day starts at the first visit (its location checked); an office day at the
office. Late is against the plan, not 10 am. Leave moves the day's calls and visits to the backup by itself, and the
kilometres come from the trail.

## What it needs

| What | From whom |
| --- | --- |
| A price per kW by type and size band, in Settings (the floor of section 22, row 4, does the same job) | Him: about ten numbers |
| A bill reading service, called from a server function (well under a rupee a bill) | A key in the repository secrets |
| The quote as a page on the web (the customer page planned since 1 Nov) | Built |
| A UPI payment link with the lead's reference | A payment account |
| The WhatsApp Business API with Meta's verification (waiting since 22 Oct) | Him: for the steps the customer does alone; until then Anjali sends from Arka and shares replies back |

## The order

Each step is one build, released on its own, on the same engine:

1. **Bill first and the instant estimate** (works with today's WhatsApp, by hand).
2. **The visit to close:** slots by area, the decider rule, confirmation on WhatsApp, the booking link with UPI and
   the papers.
3. **Signals and the worry playbook:** the quote as a page that says when it is opened.
4. **The customer acts alone on WhatsApp** (after Meta's verification).
5. **Attendance by the plan.**

Build 18's rules and section 24 (Arka plans, people report) stay: they are the people's side of the same idea.

## What Arka measures

The time from enquiry to estimate, estimate to visit and visit to booking; visits that end in nothing; days from the
booking to complete papers; each by source (Meta, referral, walk-in).
