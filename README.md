# Arka

The ST Green Energy staff app for everything after a lead: survey, quote, booking, loan, documents,
installation, DISCOM and subsidy, and service. One Flutter app for Android phones and Windows office PCs,
on a Supabase database in Mumbai. Customers never install anything; they get a web page by link.

- Start here: [docs/HANDOVER.md](docs/HANDOVER.md) (where things stand and what is next),
  [docs/PLAN.md](docs/PLAN.md) (the plan and every request) and [CLAUDE.md](CLAUDE.md) (how to work).
- Product plan: the project doc `app-draft-v2` (the live Claude Doc is the source of truth).
- Screens: the boards in [design/](design/README.md); the new look in [design/new-look/](design/new-look/README.md),
  approved 23 Nov 2026 for Build 16.
- Accounts and the first login: [docs/ACCOUNTS.md](docs/ACCOUNTS.md).

## Where things are

```
app/                    the Flutter app (Android and Windows from one codebase)
  lib/app/              start-up, routes, the shell (tab bar on phones, sidebar on wide screens)
  lib/core/             theme, tokens, the design system (lib/core/ui, read its UI.md), location
  lib/modules/<name>/   one folder per module; each has a MODULE.md
  test/                 rule tests that mirror the database tests
supabase/
  migrations/           the database, one file per change, applied in name order, never edited once live
  functions/            server functions: staff-admin (logins), drive, lead-intake, retention
  tests/run.mjs         database tests on a real Postgres (PGlite), no account needed
  config.toml           the few Supabase settings Arka changes
tool/platforms.sh       makes the Android and Windows folders on the build machine
.github/workflows/      App (test and build), Database (test and apply), the Android signing key
docs/ACCOUNTS.md        the accounts to create, in order, and the first login
```

## Build plan and status

Kept up to date after every step in [docs/PLAN.md](docs/PLAN.md), with the current state in
[docs/HANDOVER.md](docs/HANDOVER.md). The test database (arka-test) carries the demo story
(supabase/demo; reload with Actions, "Load demo data (test database only)").

## How builds work

Nothing needs Flutter on a PC. Every push to GitHub runs:

- **App** (when `app/` changes): analyses and tests the code, then builds the Android app (APK) and
  the Windows app, and puts both on the repository's Releases page as **Latest test build**, replacing
  the one before. A version tag (`v0.1.0`) makes a permanent release of that version. Android: open
  `arka-android.apk` on the phone and install it. Windows: unzip `arka-windows.zip` and run
  `Arka\arka.exe` (Windows may warn about an unknown publisher; choose More info, then Run anyway).
- **Database** (when `supabase/` changes): runs the database tests, then applies new migrations and
  deploys the server functions to the Supabase project. Until the project's secrets exist, only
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
