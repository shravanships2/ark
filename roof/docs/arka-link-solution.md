# SuryaX and Arka: one record from the lead to the PO

A solution, **not built**. Bharat asked on 7 Dec 2026 (3:43 am) for the ST Green ID to come from the
lead in Arka, for every plan to be kept in Arka's database and on the phone, for the files to survive a
reinstall, for the PO's final details to be kept in one place, and for SuryaX to have a repository of its
own. This document is the plan. Nothing in Arka is changed until he says yes, and the Arka parts are built
by Arka's rules (`CLAUDE.md` of the Arka repository: a solution first, functions only, row security,
database tests, one thread on Arka's code at a time).

Built at once, in SuryaX 5.5.0, because they need no database: App settings apart from the plan, the
additional notes and the tables of page 2 as on SolarSquare's page, the company's logo in App settings.

## 1. The words

His question: a proper term for "the final requirement" written on the PO.

| Stage | Word | What it is | Kept in |
|---|---|---|---|
| Before a price | **Requirement** | What the customer wants: size, type, parts | Arka, the quote form, half 1 (every save a version) |
| Our offer | **Quote** | The requirement with the price and terms | Arka, the quote file (STG/Q/26-27/0124, Rev 2) |
| The roof | **Roof design** | The SuryaX plan: roof, panels, structure, shade, the design PDF | SuryaX, attached to the lead in Arka (new) |
| What he booked | **Order**, printed as the **PO** (purchase order) | The **order specification**: every detail agreed at the booking, frozen, signed by both | Arka (new) |
| The work | **Job** | Registration to subsidy | Arka, Jobs |

In speech: "the final spec". On screens and paper: **Order specification**. A change after the booking is
an **Order revision** (Rev 2), never a quiet edit.

## 2. One record, end to end

1. **Lead** in Arka, code AG1042 (the ST Green ID). The requirement is filled on the call or at the visit.
2. **Site visit.** The executive opens SuryaX, New plan, **From a lead**: types 1042 or picks from his
   leads. SuryaX fills the customer's name, phone, address, the ST Green ID, the floors, the DISCOM, the
   sanctioned load, and the requirement's kW, panel make and watt. He builds the roof. Each save is kept
   on the phone and sent to Arka, on the lead. The PDF he shares is kept in Arka as the shared version.
3. **Quote.** In Arka the lead page and the quote form show the latest roof design: picture, kWp, panels,
   structure, fits or overhang. When the quote's size and the design differ, Arka says so.
4. **Booking.** Won makes the **Order** from the booked quote, its requirement version, the final roof
   design version and the plan's project details (inverter location, additional charges, cable
   lengths). It gets a number and is frozen. It prints as the PO (the paper design comes later, like
   SolarSquare's site assessment form), is signed, and the signed photo goes back on the Order.
5. **After the booking** a change is an Order revision: what changed (old and new), why, who asked, who
   approved; signed again when the price changes. The roof design gets a matching version.
6. **Everyone reads the Order**: documentation (the kW for the portal), purchase (panels, inverter, the
   structure sets from the design), installation (the structure layout plan, the civil blocks), accounts
   (price, booking amount, charges).

## 3. What is kept where

| What | Inside the app | Arka's database | The chosen folder on the phone |
|---|---|---|---|
| Plans, every version | Working copy, works offline | Yes, on the lead | A copy of each plan |
| Design PDF | Made when asked | The version shared with the customer and the Order's final one | Yes |
| Pictures of the view | | | Yes |
| Videos (when SuryaX makes them; it does not yet) | | **No** | Yes, only there |
| Company settings: company, logo, additional notes, panel models, kit, clearances, yield | A copy | Yes, one set for the company | |
| This phone's settings: feet, eye height, 3D quality, the folder | Yes | | |

**After a reinstall.** The executive logs in: every plan of his leads comes back from Arka. He taps
**Choose folder** once and picks the same folder (Documents/SuryaX): the files and videos are found again.
Android lets no app open its old folder by itself after a reinstall; one tap is the least it allows.

**Today (5.5) every plan lives only inside the app on that phone.** Uninstalling SuryaX or Clear data
deletes them. Until the link is built: never uninstall it, and share the plan file of an important plan.

## 4. Arka's database: what is added

Following Arka's rules: row security on every table, no direct writes, one function per change that checks
rights and uses the server's clock, tests in `supabase/tests/run.mjs`, applied to `arka-test` first.

| Table | One row per | Holds |
|---|---|---|
| `roof_plans` | SuryaX plan | lead, status (draft, shared, final), latest version, a summary for lists (kWp, panels, panel make and watt, structure, sets, tilt, facing, panel heights low and high, overhang, fit, units a year*, sun score), who and when |
| `roof_plan_versions` | Saved version | the plan (JSON), the summary, who saved it, on which phone, the version it was based on, the PDF when shared |
| `orders` | Order (PO) | order number, lead, job, quote and its version, requirement line and its version, roof plan and its version, the order specification as columns (kW, type, panels, inverter, structure, battery, price, discount, booking amount, pay way, bank, inverter location, additional charges, cable lengths, notes, what the customer arranges), status (draft, signed, revised, cancelled), revision, the signed photo |
| `order_revisions` | Change | field, old, new, why, asked by, approved by, signed again |
| `settings.suryax` | (a settings key) | the company's SuryaX settings |

| Function | Does |
|---|---|
| `suryax_leads(p_query)` | The leads the person may see, by code, name or phone |
| `suryax_lead(p_code)` | One lead's facts for a new plan |
| `roof_plan_save(p_plan, p_lead, p_base_version)` | Saves a version. If another phone saved after `p_base_version` it answers `stale_version`: the phone keeps both and says so, nothing is overwritten |
| `roof_plan_share(p_plan, p_version, p_pdf)` | Marks the version sent to the customer, with its PDF |
| `order_make(...)` | At Won: makes the Order (or a new last parameter of `lead_mark_won`, so old phones keep working) |
| `order_revise(p_order, p_changes, p_reason)` | An Order revision |

Rights: whoever works the lead, as for quotes. The installation team reads the final roof design and the
Order without its prices (quotes are already hidden from them).

## 5. Login, offline, and SuryaX on its own

- One login: the person's Arka login (phone number and password). "Prepared by" on the PDF becomes the
  person logged in (the accounts item of 6 Dec).
- Offline as today. Saves wait in an outbox and go when there is a network, as in Arka. The lead's facts
  are kept on the phone when the plan is made.
- SuryaX keeps working with no login (the sample, a quick check, a demo). That also keeps it sellable to
  other installers later, with their own database.

## 6. Arka's screens (built in Arka)

- Lead page: a **Roof design** card (picture, kWp, panels, structure, fits or overhang, version, when),
  Open in SuryaX, Share the PDF.
- Quote form, half 1, More details: the roof design field links the SuryaX plan; a warning when the size
  differs.
- Won: the Order is made; an Order screen; Print the PO; the signed photo.
- Job page: the Order; the structure layout plan for the installation team.

## 7. The repository

- SuryaX moves to its own private repository, **shravanships2/suryax**, with its history, its build and
  its release "SuryaX (phone): latest test build". Arka's repository keeps Arka. The database changes for
  SuryaX go into Arka's `supabase/migrations`, because the database is Arka's.
- **The signing key.** Releases from the new repository need the same two secrets as Arka,
  `ARKA_KEYSTORE_BASE64` and `ARKA_KEY_PASSWORD` (the text files saved when Arka's key was made, kept in
  the password manager). With any other key a phone must uninstall SuryaX first, and today that deletes
  every plan on it. Until the two secrets are added, the new repository builds and tests but makes no
  release.
- For the database link, later: `ARKA_SUPABASE_URL` and `ARKA_SUPABASE_ANON_KEY` as secrets of the new
  repository (the public client key; the rights are in the database).

## 8. Build order

| Step | What | Where |
|---|---|---|
| 5.5 (built) | App settings apart, the points and the tables of page 2, the logo | SuryaX |
| A | The roof plan tables and functions, the leads lookup, `settings.suryax`, tests | Arka's database |
| B | SuryaX 6.0: login, New plan from a lead, saving to Arka with the outbox, company settings from Arka, the chosen folder | SuryaX |
| C | The Roof design card on the lead page and in the quote | Arka app |
| D | The Order: tables, Won, the Order screen, revisions; then the paper PO design | Arka database and app |

Each step: written, his yes, built, tested on `arka-test`, then live.

## 9. Decisions for Bharat (defaults in brackets)

1. The words: Requirement, Quote, Roof design, Order (PO), Job; "order specification" for the final
   spec. [yes]
2. Who approves an Order revision after the booking. [the CEO; anyone may ask]
3. Where PDFs are kept. [Arka's file store, the same as its documents]
4. Which PDF versions are kept. [the shared ones and the Order's final one]
5. Who sees the Order's prices. [everyone who sees quotes; not the installation team]
6. Who may change the company's SuryaX settings. [those with Settings edit in Arka]
7. A plan with no lead (sample, quick check). [allowed; linked to a lead later]
8. The folder on each phone. [Documents/SuryaX, picked once]
9. Who builds the Arka steps (A, C, D): Arka's own thread with its request log, or this one with Arka's
   thread paused. [Arka's thread]
10. **Needed to build the Order:** a photo of today's paper PO, the customer's details covered, so the
    Order has every field of it.

## 10. Honest notes

- The three SolarSquare points are now on page 2 word for word. Two of them name a "Design Approval
  Payment" and a "payment milestone following Design Approval". ST Green's payment stages may not have a
  design approval payment; if not, those words promise a stage that does not exist. Change them in App
  settings, Design PDF, Additional notes when the wording of ST Green's stages is fixed.
- "16-20 meters will be added in the Budgets for each floor beyond G+2" is SolarSquare's rule. Keep it
  only if ST Green budgets the same way.
- Arka's Jobs are on hold since 24 Nov (Arka's `CLAUDE.md`). The Order touches Won and the job: step D
  needs his word on Jobs too.
