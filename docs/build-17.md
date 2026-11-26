# Build 17: Step 2, the quote maker (the build contract)

Started 26 Nov 2026, 5:23 pm (request R54: "great, now build this; do we have the PC version prepared too? Build
both with these new features, code it and document it"). It is his yes to sections 18 to 20 of
`docs/leads-visits-quotes.md` as changed by request R53, and to the boards on the canvas page "Quote maker:
draft" (`design/new-look/quotemaker/`, `design/new-look/quote/`). On-grid and hybrid only: off-grid is
switched off and shows "Being built". Prices by product are not in it: the price is typed.

## How it is built

- Branch `build17` from `main`; each piece on a `check/b17-<piece>` branch, checked with `bash tool/ci_check.sh`,
  then merged into `build17`. Only the final merge goes to `main` (it makes the release).
- Database first in each piece: a new migration, functions with rights checks and the server's clock, tests in
  `supabase/tests/run.mjs`, `SCHEMA.md`, `python3 tool/rpc_check.py`. Old phones keep working: the old
  functions (`requirement_save`, `quote_add`, `quote_mark_sent`, `meeting_end`, `quote_request_add`) keep their
  signatures and take the new keys inside their jsonb.
- After each piece: this file's table, `docs/HANDOVER.md` (Now) and `docs/PLAN.md` (request log), pushed.
- Jobs are on hold: nothing in this build touches them.

## The engineering choices (within the approved draft)

1. **One option is one requirement line.** A line holds both halves of the quote: half 1 (the parts as a copy of
   what was picked, in `parts`) and half 2 (`price`, `discount`, `terms`). Saved after half 1 it is a
   requirement; filled to the end it is the quote. The old part columns (`panel_brand`, `inverter_kw`, ...)
   stay filled from `parts`, so the screens of Build 16 and old phones read the same line.
2. **A quote that goes out is a `quotes` row**, a copy of the line at that moment (its parts, terms, price and
   number). Send again uses it. A sent quote whose line changed goes out again as the next revision.
3. **The number.** The customer's quote file gets its number at the first save on the lead
   (`leads.quote_file_no`, STG/Q/26-27/0124), from one counter a financial year on the server, starting above
   the number in Settings. Each line has its letter (none for the first, then B, C). A quote's number is the
   file, the letter and the revision: `STG/Q/26-27/0124-B Rev 2`. Quotes of Build 15 and 16 keep their Q-
   numbers.
4. **The product list** is two tables: makes (`product_brands`: the category, the why line, the warranty
   years) and models (`products`: the category's specs as one jsonb, a label, the warranty years, default,
   retired, the order). Kits (`quote_kits`) name the models of each part. A part typed in a quote is kept on
   the quote; the weekly list of typed parts reads the lines, and Same as or Leave is kept in
   `product_aliases`. Filled once from Quote Maker v2.11's own list (`reference/quote-maker/`) with Bharat's
   rules: Deye on-grid sizes added and made the default, ACDB and DCDB Havells or Waaree, cables Havells or
   Polycab, earthing rods GI or copper bonded.
5. **Due times live in the database** (Settings, Sales): his own quote today 7 pm until 5 pm, then tomorrow 12
   pm (or his pick); the office's in 24 hours, the same time the next working day; urgent 6 or 2 office hours.
6. **The PDF is drawn in the app** with the `pdf` package and the Poppins font (OFL), the same on the phone and
   the PC, with no network: Short (3 pages, the default) and Full (5 pages). Its figures come from Quote Maker's
   engine, ported to Dart (`quote_engine.dart`): the Agra pattern, the bill worked out slab by slab before and
   after solar with net metering, the subsidy, the payback.
7. **Sending, stage 1.** The phone shares the PDF and the message together through the share sheet (WhatsApp
   Business on the office phones). The PC saves the PDF, copies the message, opens WhatsApp with the chat and
   the message, and shows the file to drop in. Back in Arka, "Did it go?" and Yes, sent.

## The pieces

| Piece | What | State |
| --- | --- | --- |
| Q2a | The product list: makes, models, kits, typed parts; the right "Edit the product list"; filled from Quote Maker; Settings, Quote Maker, Products on the phone and the PC (paste a list, add a make, add a model, retire, default, typed in quotes); the picker (a sheet on the phone, a box in the middle on the PC) | Done 26 Nov. Database: `20261127100000_build17_products.sql` (28244f4), 25 makes, 125 models, 12 kits, 14 tests. App: `modules/quotes` (`quote_settings_screen.dart`, `quote_picker.dart`, `product_paste.dart`), the route `/settings/quote-maker` and its row in Roles and Settings |
| Q1 | The quote screen: the customer's quote file (cards on the phone, tabs on the PC); one screen in two halves (the customer card, size and type with off-grid as Being built, the kits, the parts as the PDF's table with Auto rows, More details, price and terms, the check); Finish later (mine with a due time, or the office's in 24, 6 or 2 hours); End the meeting's quote choice with the due times; the quote number given at the first save | Done 26 Nov. Database: `20261127110000_build17_quote_maker.sql` (fdd2fa5, and a fix: Short or Full alone is no new version). App: `quote_file_screen.dart`, `quote_screen.dart` (saves itself; kept on the phone with no network and saved when it is back), `quote_finish_sheet.dart`, `lead_meeting_end.dart`, `lead_actions.dart`, the route `/leads/:id/quotes` |
| Q3 | The PDF (Short and Full, on-grid and hybrid) from the engine; Preview (a step on the phone, live beside the builder on the PC); Send on WhatsApp and Yes, sent; revisions with what changed; the four WhatsApp texts (request R55); Settings, Quote Maker (numbers, the PDF, the words, the message, the payments, the earthing, the warranty years) | Done 26 Nov. App: `quote_pdf.dart` (the `pdf` package, Poppins), `quote_engine.dart`, `quote_send.dart` (the `printing` package draws the pages on the phone and the PC), `quote_rules.dart` (`messageKind`) |
| H | The merge, the release, the Build 17 test list in `docs/testing-notes.md` | Checks green on `check/b17-q1`: 1033 database tests, the analyzer clean, the unit tests (`test/quotes_test.dart`), 16 screenshots (`test/screenshots/quotes_shots_test.dart`), the Android and Windows builds. The test list is "Build 17: what to test" |

What the PC has now: the quote file as tabs over the builder, with the PDF live beside it, Finish later and Send on
WhatsApp at the top, and the option's menu (Save as kit, All details, Remove) in the builder's head; Settings,
Quote Maker with its seven tabs. Left for a later pass on the PC, from the board `QuoteBuildWindows.png`: the
builder in two columns (Type, Size and Kit in one card; Change on each part; the price and terms in one row),
Compare A and B at the top, Short or Full and the page pictures with Download beside the PDF (Preview and send
has them meanwhile). On the phone and the PC, Settings, Quote Maker still lacks the search and the Last
changes card of `QuoteProductsWindows.png`.

## Not in this build

Prices by product and kit prices (they wait for Bharat's figures; the list is shaped to take a price on each
row). Sending by itself through the WhatsApp API (stage 2). Off-grid. Commercial pages. Jobs (on hold).
