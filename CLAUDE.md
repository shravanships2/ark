# Arka: guide for Claude

Arka is ST Green Energy's staff app: one Flutter codebase for Android phones and Windows PCs, on a Supabase
database in Mumbai, with no-login web pages for customers to come. ST Green installs rooftop solar in Agra
under the PM Surya Ghar scheme. Bharat Tyagi is the product owner and decides what is built.

## Read first, every session

1. `docs/HANDOVER.md`: where things stand, what is next, where everything lives.
2. `docs/PLAN.md`: the plan and every request from Bharat, newest first. The newest request wins over older
   docs.
3. This file.
4. For the task at hand: `docs/leads-visits-quotes.md` (the solution for leads, visits, quotes and the
   technical survey: the spec for Steps 1 and 2), `docs/testing-notes.md` (requirements by note number),
   `supabase/SCHEMA.md` (the database contract), `app/lib/core/ui/UI.md` (the design system), the module's `MODULE.md`,
   `design/README.md` and `design/new-look/README.md` (the boards).

## Keep threads in step

- Do only what Bharat asked, in his order. Ask him before changing a decision he made or starting something
  he did not ask for.
- Jobs are on hold since 24 Nov 2026: change nothing in the Jobs module, its screens or its database
  functions unless Bharat asks. The one change he asked for (25 Nov): a label on Jobs saying they show sample
  data and are not fully built. The work is leads, quotes, inventory and attendance, in the order of
  `docs/PLAN.md`, section 3.
- A big change is written as a solution first, with no code, and built only after Bharat's yes.
- One thread works on the code at a time. Start with `git fetch origin` and `git log origin/main -5`; if
  `main` or the request log moved past what the handover says, follow the newer state.
- After every step: update the Now section of `docs/HANDOVER.md` and the request log of `docs/PLAN.md`,
  commit both to `main`, and copy both into the claude.ai project "STG Whole workflow" as
  `claude/arka-handover.md` and `claude/arka-plan-and-requests.md`. If your session cannot reach the
  project, tell Bharat the project copies are behind.
- Commit and push often: a session folder is gone the next day. Near the usage limit, save first and write
  down what is done and what is left.
- Work on one piece at a time. Seven sub-agents side by side used the whole usage limit in Build 15 and all
  stopped half done.
- Each build ends with one release and a test list (what to check, as which login) in
  `docs/testing-notes.md`.

## Rules for code and text

- English only, plain and short. No en or em dashes anywhere: code, comments, strings, SQL, docs and commit
  messages. Check with `grep -rnP "[\x{2013}\x{2014}]" <files>`.
- Words come from the glossary in `docs/build-14.md`, section 1. The app never shows a raw database value:
  each module's `*_words.dart` gives the words.
- Bharat's words describe the problem, not the spec: build an engineered solution in proper solar, banking
  and CRM terms.
- Rules live in the database. Staff never write rows directly: every change is a public function that
  checks rights and uses the server's clock. A new table gets row security and its policies in the same
  migration; a new `private` function gets its execute rights revoked (`supabase/tests/run.mjs` fails
  otherwise). A migration is never edited once applied: add a new one.
- Old phones keep working: never break an existing function signature; new parameters go at the end, with
  defaults.
- `view.all` is read only: no function's permission check counts it.
- Screens are built only from `app/lib/core/ui` (no bare Material look), match their boards, and have
  screenshot tests in `app/test/screenshots/`.
- The new look (approved 23 Nov 2026, `design/new-look/`) is applied in Build 16. Until it lands, the code
  follows `design/css/arka-ui.css`; from then on the new look wins on colour, type, cards and icons, and the
  1 Nov boards in `design/boards/` give only the layout and content of screens that were not redrawn.
- The look has a name since 26 Nov 2026: **Sunlit** (request R45). When Bharat asks for something "in Sunlit" he
  means the rules in `design/new-look/README.md`, section "Sunlit": the 3D pictures lit from the top left, the
  logo's colours, calm white cards, big figures with plain words, one job at a time.
- Icons and drawings come from the 3D set in `design/new-look/art3d/` (approved 25 Nov 2026; use the PNG
  copies). Only arrows, a tick inside text and the glyph on a filled button are plain line icons. A
  missing picture is drawn in the same finish first (`design/new-look/README.md`). WhatsApp buttons carry
  the WhatsApp icon Bharat gave on 25 Nov (`app/assets/brand/whatsapp.png`), unchanged and never redrawn; swap
  in Meta's official file before a public release (`docs/leads-visits-quotes.md`, section 14).
- Every provider that shows database rows uses `watchLive` with the tables it reads.
- Every new error code gets plain words in its repository's `explain()`.
- Keys and passwords never go into the code, a doc or a chat; they live in the repository secrets.

## Where things are

```
CLAUDE.md               this guide
docs/                   HANDOVER.md, PLAN.md, testing-notes.md, ACCOUNTS.md, build contracts and status
design/                 the 1 Nov boards (boards/, css/arka-ui.css) and the new look (new-look/)
app/                    the Flutter app (Android and Windows from one codebase)
  lib/app/              start-up, routes, the shell (tab bar on phones, sidebar on wide screens)
  lib/core/ui/          the design system (read UI.md); being_built.dart lists the unbuilt Windows pages
  lib/core/data/        the live feed, the offline outbox
  lib/modules/<name>/   one folder per module, each with a MODULE.md
  test/                 unit tests; test/screenshots renders screens to pictures on GitHub
supabase/
  migrations/           the database, one file per change, applied in name order
  functions/            server functions: staff-admin, drive, lead-intake, retention
  tests/run.mjs         database tests on a real Postgres (PGlite), no account needed
  demo/demo_data.sql    the demo story for the test database
  SCHEMA.md             tables, functions and error codes
tool/                   ci_check.sh, rpc_check.py, compare.py, platforms.sh
reference/              quote-maker/: the source of Quote Maker v2.11 as an archive, with a note on how to read it
.github/workflows/      App, Check, Database, demo data, logins, the signing key
```

## Commands

- Database tests, under a minute: `cd supabase/tests && npm ci && cd ../.. && node supabase/tests/run.mjs`
- App checks: there is no Flutter here; GitHub builds it. Work on a `check/<part>` branch, commit, then run
  `bash tool/ci_check.sh`. It pushes, waits for the Check workflow, prints analyzer errors and test
  failures, and brings the screenshots back into `ci/shots/`. Put `[native]` in the commit message to also
  build the Android and Windows apps.
- `python3 tool/rpc_check.py`: every database call in the app checked against the migrations.
- `python3 tool/compare.py design/boards/<Board>.png ci/shots/<shot>.png out.png`: a board and a screenshot
  side by side.
- Runs and logs: `gh run list -R shravanships2/ark`, `gh api repos/shravanships2/ark/actions/jobs/<id>/logs`.
- Flutter 3.29.3 (pinned in `.github/workflows/app.yml`), flutter_riverpod, go_router, supabase_flutter,
  lucide_icons.

## Branches and releases

- `main` is what is released. A push to `main` that touches `app/**` or `tool/**` builds both apps and
  replaces "Latest test build" (the `test-latest` release, named "Build" plus the App workflow's run number).
  A push that touches `supabase/**`, `SCHEMA.md` included, runs the database tests, applies the migrations
  to the test database `arka-test` and deploys the server functions. Changes to `docs/`, `design/` or the
  Markdown files at the root start nothing.
- Build work happens on a build branch (such as `build16`) and `check/*` branches. Only the final merge of
  a build goes to `main`, after its checks pass. A `v*` tag makes a permanent release.
- Workflows run by hand: App (rebuild), Database (applies again and passes the Drive and lead intake
  secrets), "Load demo data (test database only)", "Make or reset a login", "Make the Android signing key"
  (once only: a new key makes everyone reinstall).
- In a cloud session: clone with `--depth 1`, and push with `git -c push.negotiate=true push -u origin <branch>`.
- End commit messages with the attribution lines your session gives.
