# SuryaX: Solar Roof Planner (phone), version 5: Blocks

> **Moved (7 Dec 2026).** SuryaX now lives in its own repository, **`shravanships2/suryax`**, with this
> folder's whole history. This folder is frozen at version 5.5.0: change nothing here. Builds and releases
> come from the new repository (Releases, "SuryaX (phone): latest test build"). SuryaX's tables and
> functions in Arka's database are made in this repository, under `supabase/migrations`, by Arka's rules.

**Start with `CLAUDE.md` in this folder**: the handover with the goal, every feature, the engine's rules,
the decisions, the open points and what comes next. It is updated with every build.

SuryaX: Solar Roof Planner (called Roof Planner until version 5.4) is ST Green Energy's Android app for the site executive: the house and everything around it
built as blocks in 3D, sizes in millimetres, the panels placed by the app or by hand, the sun and the
shade worked out from the geometry, the result shared from the phone.

It sits in this repository next to Arka and shares nothing with it but the look and the signing key.
Arka's folders (`app/`, `supabase/`, `tool/`) and builds are not touched by anything here.

The solution this version builds is in `docs/blocks-solution.md` (Bharat's yes on 2 Dec 2026).
Version 5.1 adds the prefabricated kit, the panels by size, Draw, walls of their own height and chajjas:
`docs/structure-solution.md` (his "now build the app" on 5 Dec 2026), section 17 for what is in.
Version 5.2 adds sets joined by their purlins, tree shapes and towers with partial shade, the design
document (PDF) with its preview, project details, and the guide with worked examples. Versions 5.3 to
5.5 are described in `CLAUDE.md` (section 4); the plan for the link to Arka's database is
`docs/arka-link-solution.md` (not built).

## What is where

| Folder | What it holds |
|---|---|
| `www/` | The app itself: pages, styles, scripts and pictures (`img/`: the ST Green logo, the app's icon). The same files run in a browser. |
| `www/js/engine/` | The engine, no screen in it: `units` (mm, feet and inches, metres), `geo` (outlines), `sun`, `plan` (blocks standing on blocks, the site stacked), `kit` (the panels we fit by size, the prefabricated kit and its tables), `shapefit` (an outline from tape lengths and diagonals), `solar` (tables of panels, their legs or kit columns, whether they fit), `shade` (rays to the sun against every block), `layout` (the panels placed by themselves), `report` (issues, check list, the message). |
| `www/js/vendor/` | The 3D drawing library (three.js), bundled, so the app works with no network. |
| `www/js/scene.js` | The 3D site: every block and table its own group, materials, the sun and its shadows, picking. |
| `www/js/camera.js` | The camera like a map: one finger slides, pinch zooms where the fingers are, twist turns, two fingers up tilt, double tap comes closer; never inside a block. Looking straight down (Top) it is a flat plan with no perspective. |
| `www/js/app.js` | State and flow: the plans, every change with undo, the site worked out again, the panels placed in the background. |
| `www/js/edit.js` | Fingers on the view: pick, hold to lift, drag with snapping and live distances, stretch, raise, turn, shape corners, tables moved and turned with a live fit check. |
| `www/js/build.js`, `solarui.js`, `sunui.js`, `share.js` | The four tabs and the cards of a picked block or table. |
| `www/js/draw.js`, `kitui.js` | Draw: an outline wall by wall with arrows and numbers on the tray. Settings for the panel models and the structure kit. |
| `www/js/doc.js` | The design document: eleven A4 pages drawn on a canvas (3D pictures and drawings), the preview, the PDF writer, project details, the company details and additional notes of Settings. |
| `www/js/guide.js` | How to use: the work in five steps and worked examples, each a plan built by code. |
| `www/js/picture.js` | The map picture under the site and tracing buildings on it. |
| `www/js/tools.js` | Measuring with the phone: heights by the camera and the tilt sensor, the compass. |
| `www/js/ui.js`, `store.js`, `main.js` | Sheets and the number pad (mm, ft in, m); storage on the phone; start-up. |
| `www/js/v4/` | The engine of version 4 and the Windows app, kept to read old plan files. |
| `design/` | The ST Green logo (S7) and the app icon: `app-icon.py` draws the icon in every Android size and as SVG. |
| `android/` | The Android app: one small screen that shows `www/` and gives it the camera, the file picker, sharing, a short buzz and the Back button. No libraries. |
| `tools/` | `build.mjs` gathers the pages for the Android build, `serve.mjs` serves them on a PC, `emulator-check.sh` opens the built app on an emulator and takes pictures of the screens in `screens.txt`. |
| `test/` | `blocks.test.js`: the engine; `v4.test.js`: the old engine; `ui/fingers.cjs`: the app touched the way a finger does, in a phone-size Chrome. |

## Builds

Every push to the branch `roof-planner` (and later `main`) that changes `roof/` runs the workflow
**Roof Planner** (`.github/workflows/roof.yml`):

1. the engine tests and the finger tests,
2. the Android build, signed with the ST Green key from the repository secrets (docs/ACCOUNTS.md,
   step 6; until that key is set up each build has a temporary key and replaces the old app only
   after an uninstall),
3. the release **SuryaX (phone): latest test build** on the Releases page, holding `suryax-android.apk`
   (before 5.4: Roof Planner (phone), `roof-planner-android.apk`),
4. the app opened on an emulator, with pictures of its screens pushed to the branch `shots/roof`.

To take the emulator pictures again without building: Actions, Roof Planner, Run workflow, branch
`roof-planner`, only: `emulator`. It opens the app of the latest test build.

The emulator runs plain Android, without Google Play services, on purpose. With Play services, a
slow emulator (it has no graphics chip) makes Play services stop answering; Android then closes it
and every app that holds one of its fonts, and the app's page does. That closed the app twice a run
and put the wrong screen on two pictures. Nothing in the app was at fault, and the app keeps every
change saved, so on a phone such a close loses nothing.

Keys and passwords never go into the code. App text is plain English, short, with no em or en dashes.

## Trying it on a PC

```
node roof/tools/serve.mjs          # then open http://localhost:8770/ in Chrome, phone view
node --test roof/test/*.test.js    # the engine tests
node roof/test/ui/fingers.cjs      # the finger tests (npm install playwright; npx playwright install chromium)
```

`index.html?demo=1` opens the sample site; `&tab=solar`, `&sel=b:mumty`, `&sel=t:1`, `&view=top`,
`&view=near`, `&shape=1`, `&sheet=add`, `&score=1`, `&zone=1`, `&tool=height`, `&trace=1` and the like
jump to a screen (see `www/js/main.js`).
