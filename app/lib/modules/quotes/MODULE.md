# The quote maker

Build 17 (requests R52 to R55; the solution is `docs/leads-visits-quotes.md`, sections 18 to 20; the contract is
`docs/build-17.md`). Quote Maker v2.11 inside Arka, for the phone and the PC from one codebase: one quote screen in
two halves (what he wants; the price and terms), the same at a visit or not; the customer's quote file with options
A, B, C and one number, STG/Q/26-27/0124 with -B and Rev 2; the product list with its kits in Settings; the PDF
drawn by Arka in the Sunlit design, Short (the simple quote of 1 Dec: 2 pages, the default) or Full (5 pages), each with its
pages in an order of the quote's or Settings' choosing; and sending on WhatsApp with
the right one of four texts. On-grid and hybrid only: off-grid shows "Being built". The price is typed, there is no
price list.

The database decides every rule. These screens read `product_brands`, `products`, `quote_kits`, `requirement_lines`,
`quotes`, `quote_requests` and `settings` (all live through `watchLive`) and call `requirement_save`, `quote_issue`,
`quote_mark_sent`, `quote_attach`, `quote_finish_later`, `quote_due_times`, `product_typed_list`,
`product_brand_save`, `product_save`, `products_add`, `product_retire`, `product_default`, `quote_kit_save`,
`product_alias_set` and `settings_update` (contract: `supabase/SCHEMA.md`, "Build 17"). Rights: `quotes.make`
makes and sends quotes; `products.edit` changes the product list and its kits; `settings.edit` changes Settings,
Quote Maker; `view.all` reads everything and changes nothing; everyone else sees Settings, Quote Maker read only.

## Routes

| Path | Screen |
| --- | --- |
| `/leads/:id/quotes` | `QuoteFileScreen`: the quote file. `?line=<option>` opens one, `?how=visit` says it came from a meeting, `?new=1` starts a new option from the kits |
| `/settings/quote-maker`, `/more/settings/quote-maker` | `QuoteMakerSettingsScreen`: on the PC the seven tabs; on the phone the list of the seven pages |
| `/settings/quote-maker/:tab`, `/more/settings/quote-maker/:tab` | one page on the phone: `products`, `kits`, `pdf`, `message`, `numbers`, `calculations`, `payments` |

The lead page opens them through `lead_actions.dart`: `openQuotes` (the file), `openMakeQuote` (the file, or the
option to finish when there is only one; a revise task opens its option) and `openRequirement` (a requirement line is
the top half of the quote, so it opens the quote screen; `how: 'visit'` from End the meeting). The quote desk's
request opens the quote file with Make the quote.

## Files

| File | What it does |
| --- | --- |
| `quote_screen.dart` | `QuoteScreen`: Half 1 (the customer from the lead, size and type, residential or commercial, a kit, the system as the PDF's table, More details) and Half 2 (price, discount, the subsidy, payment terms, the contact on the quote, The PDF: Short or Full, the front page, the pages); the check line names what is left; the draft saves itself 0.9 s after a change (kept on the phone when there is no network); Preview and send, Finish later. `embedded` is the PC's builder column |
| `quote_file_screen.dart` | `QuoteFileScreen`: on the phone the options as cards with their number, state and price, and Add an option (from this one with a new size, hybrid, another make, a kit, or empty); on the PC the options as tabs over the builder with `LiveQuotePdf` beside it |
| `quote_picker.dart` | `pickPart` (makes, then models with what fits; the inverter for the size and phase; Type it when it is not in the list, with Add to our list for `products.edit`), `pickMakes` (cables, the ACDB and DCDB), `pickEarthing`; `showQuoteSheet`, `SheetHead` |
| `quote_finish_sheet.dart` | `showFinishLater`: I finish it later (today by 7 pm, tomorrow by 12 pm, or a time picked) or The office makes it (in 24 hours, or urgent in 6 or 2, with a note and who sends it) |
| `quote_send.dart` | `QuoteSendPage`: the quote made (`quote_issue`), the PDF as pictures, Short or Full, its file name, the message (the right one of four, changeable for this send), Send on WhatsApp (the phone shares the PDF with the text; the PC saves it in Documents\Arka Quotes, copies the text and opens the chat), then "Did it go?" and Yes, sent (`quote_mark_sent`, the PDF kept with `quote_attach`). `LiveQuotePdf` (the PC), `quoteDocOf`, `messageValues`, `quotePdfPagesProvider` (the pages as pictures through `printing`; tests put their own in) |
| `quote_pdf.dart` | `buildQuotePdf`: the pages of a quote, A4, Poppins: Short is the simple quote (`design/new-look/quote/simple`: page 1 in version A or C, home or commercial; page 2, the steps, how he pays us, Ready to book with the contact), Full the five Sunlit pages (`design/new-look/quote`); `QuoteDoc` is everything it prints; `QuotePdfAssets` reads the fonts and pictures once |
| `quote_settings_screen.dart` | `QuoteMakerSettingsScreen`: Products (categories, makes with their models, the default, Offered on or off, Add a make, Add a model, Paste a list, Typed in quotes with Add to our list, Same as, Leave), Kits, PDF (Short or Full, the short quote's front page, the pages of each in their order, its words with Reset), WhatsApp message (the four texts and their blanks), Quote numbers (prefix, digits, the year, the next number), Calculations (subsidy, units a kW makes in Agra, earthing, the office's size), Payment terms |
| `quote_widgets.dart` | The pieces of the screens: `PartPicture`, `QuoteMark`, `QuotePartRow`, `DueTiles` with `dueWords`, `OptionLetter`, `CountStepper`, `QuoteBottomBar` (the check line, Preview and Finish later), `KitCard`, `PriceRow` |
| `quote_engine.dart` | Quote Maker's engine: units by month on the Agra pattern, the bill before and after on Torrent's slabs, savings, the subsidy, payback, the payment steps; `inr`, `indian`, `kwText` |
| `quote_rules.dart` | What the screens decide with the engine: a part from a product, the panels for a size, the cable for the size and phase, the inverters that fit, filling a draft from a kit, what is missing, the warnings that never block, the option's name, quote numbers short, the PDF's file name, `fillMessage`, `figuresOf`, `messageKind` (request R55), the simple quote's rows and warranties (`simpleRows`, `simpleWarranties`), the box's one make, the cable lengths, the segment, the front page and the pages of a quote |
| `quote_models.dart` | `ProductBrand`, `Product`, `QuoteKit`, `ProductList`, `TypedPart`, `QuoteSettings` (with the four messages' defaults), `QuoteDue`, `QuoteDraft` (both halves of an option, as `requirement_save` takes them) |
| `quote_repository.dart` | `QuoteRepository` (every call above, with `explain()` for each error code) and the providers: `productListProvider`, `quoteSettingsProvider`, `quoteSalesBitsProvider`, `typedPartsProvider`, `quoteDueTimesProvider`, `staffContactProvider` |
| `product_paste.dart` | Paste a list: lines such as "Waaree 580 W TOPCon DCR" read into a make and a model with its specs, shown to check before `products_add` |
| `quote_words.dart` | Every word the quote screens show for a database value, the PDF's words Settings can change (`pdfWordDefaults`), the message blanks |

## The four WhatsApp texts (request R55)

Arka picks the text from what went to that customer before (`messageKind`): the first quote is **new** (Quote
Maker's message); a sent quote that changed, Rev 2, is **revised** and says what changed ("HDG to ZAM; ₹1,91,000 to
₹1,98,000", from `quote_issue`); another option after one went is **option**; the same quote again is **again**
(a new last day, or he lost it). All four are in Settings, Quote Maker, WhatsApp message, with blanks such as
`{name}`, `{quote_no}`, `{changes}`; each send can change its text.

## Assets

`assets/quote/` holds the PDF's part pictures, icons and logo (from `design/new-look/quote`); `assets/fonts/quote/`
holds Poppins (SIL Open Font License, `OFL.txt` beside it), used only inside the PDF. The app's own type stays Inter.

## Tests

`test/quotes_test.dart`: the money, the subsidy, the panels for a size, the quote numbers, the four texts, the
figures, Paste a list. `test/screenshots/quotes_shots_test.dart` (fakes in `quotes_fakes.dart`, Manoj Tiwari's
story): the quote file, the quote screen (on-grid, hybrid, new), the picker, Finish later, send, the PC workspace,
Settings, Quote Maker on the phone and the PC; it also writes the three PDFs as files next to the pictures
(`ci/shots/quote_*.pdf` after `tool/ci_check.sh`).
