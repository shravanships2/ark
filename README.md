# Arka

The ST Green Energy staff app for everything after a lead: survey, quote, booking, loan, documents,
installation, DISCOM and subsidy, and service. One Flutter app for Android phones and Windows office PCs,
on a Supabase database in Mumbai. Customers never install anything; they get a web page by link.

- Product plan: the project doc `app-draft-v2` (the live Claude Doc is the source of truth).
- Screens: the Arka design canvas.
- Accounts and the first login: [docs/ACCOUNTS.md](docs/ACCOUNTS.md).

## Where things are

```
app/                    the Flutter app (Android and Windows from one codebase)
  lib/app/              start-up, routes, the shell (tab bar on phones, sidebar on wide screens)
  lib/core/             theme tokens, shared widgets, location
  lib/modules/<name>/   one folder per module; each has a MODULE.md
  test/                 rule tests that mirror the database tests
supabase/
  migrations/           the database, one file per change, applied in name order, never edited once live
  functions/            server functions (staff-admin makes and looks after logins)
  tests/run.mjs         database tests on a real Postgres (PGlite), no account needed
  config.toml           the few Supabase settings Arka changes
tool/platforms.sh       makes the Android and Windows folders on the build machine
.github/workflows/      App (test and build), Database (test and apply), the Android signing key
docs/ACCOUNTS.md        the accounts to create, in order, and the first login
```

## Build plan and status

| Sprint | What it delivers | Status |
| --- | --- | --- |
| 3a Foundation | Login, roles editor, people, customers, recipe engine, offline copy, Drive upload test, Home with check-in and location | Started (see below) |
| 3b CRM | Website form with ad tags, Make.com webhook, follow-up engine and Needs attention, survey board, survey with measurements, eligibility, quote history, Agentive IVR, technical site checks | Not started |
| 3c Operations | Tasks with owners and helpers, locks, escalations, My Day, people on the job, documents, photos, scanners, installation check and approval | Not started |
| 3d Money and customers | Token, cash plan, loan lane with documents and letters, WhatsApp, tracking page with stage contacts | Not started |
| 3e Owner and import | Dashboards, Settings, attendance reports, old leads typed in, running jobs entered, backups | Not started |
| 3f Quote Maker | v2.11 rebuilt as a module for Windows and Android, with its Settings, both designs and its tests | Not started |

Sprint 3a so far:

- Database, tested (282 checks pass): staff, roles and rights, customers, Settings, holidays, the whole
  attendance rule set (grace minutes, the 2-hour late block, days off, excused days, away and its
  approval request, early leave, the 7 pm auto check-out, the monthly notice and alert, the month
  report, the on-time streak, nobody deciding their own), the location trail with its 90-day limit,
  notifications, the activity log, check-in selfies, phone-number logins, row security on every table,
  and guards that keep later tables and functions closed by default.
- App, written and waiting for its first build: login with phone number and password, the shell,
  Home with check-in (selfie and location) and check-out, More with log out. Other tabs show which
  sprint brings them.
- Next in 3a: People and the roles editor (using the staff-admin function), customers, the offline
  copy, the Google Drive upload test, the recipe engine.

## How builds work

Nothing needs Flutter on a PC. Every push to GitHub runs:

- **App** (when `app/` changes): analyses and tests the code, then builds the Android app (APK) and
  the Windows app, and puts both on the repository's Releases page as **Latest test build**, replacing
  the one before. A version tag (`v0.1.0`) makes a permanent release of that version. Android: open
  `arka-android.apk` on the phone and install it. Windows: unzip `arka-windows.zip` and run
  `Arka\arka.exe` (Windows may warn about an unknown publisher; choose More info, then Run anyway).
- **Database** (when `supabase/` changes): runs the database tests, then applies new migrations and
  deploys the staff-admin function to the Supabase project. Until the project's secrets exist, only
  the tests run.
- **Make the Android signing key**: run once by hand (docs/ACCOUNTS.md, step 6).

The Flutter version is pinned in `.github/workflows/app.yml` and upgraded on purpose. The Android and
Windows folders are made fresh by `tool/platforms.sh` on each build; they get committed once they carry
our own icons, Firebase and other settings.

## Working rules for this code

- App text is plain English, short, with no em or en dashes.
- Rules live in the database and are tested there; the app shows them and calls the database's
  functions. Where the app needs the same rule offline it mirrors it, with the same test cases.
- Staff never write important rows directly: actions go through database functions that check rights
  and use the server's clock.
- A new table gets row security and its policies in the same migration; a new function in `private`
  gets its execute rights revoked. `supabase/tests/run.mjs` fails the build if either is missed.
- Keys and passwords never go into the code or the chat. They live in the repository secrets
  (Settings, Secrets and variables, Actions) and reach the app only at build time.

## Running the database tests yourself

```
cd supabase/tests && npm ci && cd ../.. && node supabase/tests/run.mjs
```
