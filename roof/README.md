# Roof Planner (phone)

The ST Green Roof Planner as an Android app for the site executive: build the roof as blocks in 3D,
measure with the tape and the phone, place the solar, see the sun and the shade, share the result.

It sits in this repository next to Arka and shares nothing with it but the look and the signing key.
Arka's folders (`app/`, `supabase/`, `tool/`) and builds are not touched by anything here.

**Next: the Blocks rebuild.** Read `docs/blocks-solution.md` first: the solution Bharat reads before any
code (2 Dec 2026). Nothing of it is built yet.

## What is where

| Folder | What it holds |
|---|---|
| `www/` | The app itself: pages, styles and scripts. The same files run in a browser. |
| `www/js/engine/` | The roof engine (shape, sun, shade, solar layout), shared with the Windows app. |
| `www/js/vendor/` | The 3D drawing library (three.js), bundled, so the app works with no network. |
| `www/js/scene.js` | The 3D scene: every thing its own group, two cameras (3D and Top), picking, the map picture. |
| `www/js/app.js` | State and flow: the plans, opening and saving, every change with undo. |
| `www/js/edit.js` | Finger work on the 3D view: pick, drag, stretch, raise, the solar, drawing the roof outline. |
| `www/js/tabs.js` | The tray of each tab (Roof, Things, Around, Solar, Show) and their sheets. |
| `www/js/tools.js` | Measuring with the phone: heights by the camera and the tilt sensor, the compass. |
| `www/js/ui.js`, `store.js`, `main.js` | Sheets and the feet and inches pad; storage on the phone; start-up and what the phone calls. |
| `android/` | The Android app: one small screen that shows `www/` and gives it the camera, the file picker, sharing and the Back button. No libraries. |
| `tools/` | `build.mjs` gathers the pages for the Android build, `serve.mjs` serves them on a PC, `emulator-check.sh` opens the built app on an emulator and takes pictures of the screens in `screens.txt`. |
| `test/` | The engine's tests, and `ui/fingers.cjs`: the app touched the way a finger does, in a phone-size Chrome. |

## Builds

Every push to the branch `roof-planner` (and later `main`) that changes `roof/` runs the workflow
**Roof Planner** (`.github/workflows/roof.yml`):

1. the engine tests and the finger tests,
2. the Android build, signed with the ST Green key from the repository secrets (docs/ACCOUNTS.md,
   step 6; until that key is set up each build has a temporary key and replaces the old app only
   after an uninstall),
3. the release **Roof Planner (phone): latest test build** on the Releases page, holding `roof-planner-android.apk`,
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

`index.html?demo=1` opens the sample house; `&tab=solar`, `&view=top`, `&sel=ob:o1`, `&tool=height`
and the like jump to a screen (see `www/js/main.js`).
