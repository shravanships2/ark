# Roof Planner (phone)

The ST Green Roof Planner as an Android app for the site executive: build the roof as blocks in 3D,
measure with the tape and the phone, place the solar, see the sun and the shade, share the result.

It sits in this repository next to Arka and shares nothing with it but the look and the signing key.
Arka's folders (`app/`, `supabase/`, `tool/`) and builds are not touched by anything here.

## What is where

| Folder | What it holds |
|---|---|
| `www/` | The app itself: pages, styles and scripts. The same files run in a browser. |
| `www/js/engine/` | The roof engine (shape, sun, shade, solar layout), shared with the Windows app. |
| `www/js/vendor/` | The 3D drawing library (three.js), bundled, so the app works with no network. |
| `android/` | The Android app: one small screen that shows `www/` and gives it the camera, the file picker, sharing and the Back button. No libraries. |
| `tools/` | `build.mjs` gathers the pages for the Android build, `serve.mjs` serves them on a PC, `emulator-check.sh` opens the built app on an emulator and takes pictures. |
| `test/` | The engine's tests. |

## Builds

Every push to the branch `roof-planner` (and later `main`) that changes `roof/` runs the workflow
**Roof Planner** (`.github/workflows/roof.yml`):

1. the engine tests,
2. the Android build, signed with the ST Green key from the repository secrets,
3. the release **Roof Planner (phone): latest test build** on the Releases page, holding `roof-planner-android.apk`,
4. the app opened on an emulator, with pictures of its screens pushed to the branch `shots/roof`.

Keys and passwords never go into the code. App text is plain English, short, with no em or en dashes.

## Trying it on a PC

```
node roof/tools/serve.mjs          # then open http://localhost:8770/ in Chrome, phone view
node --test roof/test/*.test.js    # the engine tests
```
