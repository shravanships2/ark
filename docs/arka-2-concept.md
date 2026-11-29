# Arka 2: the same engine, a new experience (proposed 29 Nov, request R70)

He asked: if we started again with everything learned, could leads, the CRM, quotes and attendance (all but Jobs)
be redesigned to be much better and more efficient? A short proposal.

## The answer: restart the experience, not the code

- **Keep the engine.** Every rule lives in the database and works: 1,083 database tests, the call log matching, the
  cadences, offline work with its outbox, the quote maker, the follow-up rules of Build 18. Rewriting it would cost
  months and bring back bugs that are fixed.
- **Redo the screens.** They grew feature by feature over 18 builds, and each feature added a card, a sheet or a line:
  three lists that overlap (Home, My Day, Needs attention), many sheets, long sentences, a free next action. That is
  where the time and the clutter are.

## Eight ideas

| # | Idea | What it replaces |
| --- | --- | --- |
| 1 | One Today list for each person: what to do next, in order, one button on each row | Home, My Day, Needs attention, Calls to log, help requests and spot checks as separate places |
| 2 | Arka plans, people report (solution, section 24): no free next action; no answer costs no tap; Connected costs two | The Next action sheet, types, reasons |
| 3 | One customer record from the first call to service: the lead, its quotes and later its job, with Progress and one timeline | Lead page, customer page and job page as separate worlds |
| 4 | The phone does the typing: the call log logs calls, the location checks visits, Share to Arka brings WhatsApp in, voice notes later | Typed logs and typed visits |
| 5 | A home for each role: the executive (Today and the day's visits on a map), Anjali (the queue: new, handed back, late with the team, spot checks), the CEO (the scorecard, quotes to approve, money); the Founder reads | One set of screens for everyone, filtered by rights |
| 6 | Four tabs: Today, Customers (one search for everything), Quotes, More; Windows the same with wide tables | Home, My Day, Leads, Jobs, More |
| 7 | Attendance inside Today: checking in is the first row of the day; leave and cover set themselves | A separate check-in flow |
| 8 | Labels, not sentences; a word appears once on a screen | Descriptions on every row |

## How, without a big bang

Three builds on the same engine, each one release, each usable on its own:

1. **Today and the next action:** the Today list, section 24 (Arka plans, Can't today, Hand back), section 23's clean
   rows and lead card, the guardrails.
2. **The customer record and the roles:** one search, the customer page, Anjali's queue, the CEO's home.
3. **Attendance and the rest:** check-in inside Today, the quote screens tidied, the Windows pages.

Jobs stay as they are (on hold) and join the customer record when they come back.
