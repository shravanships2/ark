# One-tap updates

Testing note 48, Build 15 (docs/build-15.md, 5.4). When a newer build is out, Arka says "New build, tap to
update" on opening and installs it, on Android and on Windows, so nobody reinstalls by hand from GitHub.

## Routes

| Route | Screen | What it is |
| --- | --- | --- |
| `/updates` | `UpdatesScreen` | This build, the latest test build, Update now and Look again now (for More to link to) |

The offer itself is a strip at the top of the app (`UpdateBanner`, in the shell) opening the sheet
(`showUpdateSheet`).

## Files

| File | What it does |
| --- | --- |
| `update_check.dart` | Plain Dart, tested in `test/app_day_test.dart`: the release (`latestReleaseApi`, the public GitHub API for the `test-latest` release), "Build N" and the commit from its notes, `isNewerBuild`, the files (`arka-android.apk`, `arka-windows.zip`, with GitHub's SHA-256), `installFailureWords` (Android's refusals in plain words), `windowsUpdateScript` and `readUpdateResult` |
| `update_service.dart` | `UpdateController` (`updateControllerProvider`): looks on opening and after 6 hours away; installs with `ota_update` on Android and with the zip and the script on Windows; `UpdateState` |
| `update_widgets.dart` | `UpdateBanner`, `UpdateSheet`, `UpdateBody`, `UpdatesScreen` |
| `updates_routes.dart` | The route above |

## How it works

- The build machine numbers each build with its run number: the app gets it as `Env.build`
  (`--dart-define=ARKA_BUILD`), and the release notes start "Build N, from commit abc1234." A build with no
  number (made by hand, or by a check run) is never offered one. A newer N offers it.
- The look: `GET https://api.github.com/repos/shravanships2/ark/releases/tags/test-latest`, no login (GitHub
  allows 60 looks an hour from one address; each device looks once on opening and again after 6 hours).
- Android: `OtaUpdate().execute(apk url, destinationFilename, sha256checksum: GitHub's digest,
  usePackageInstaller: true)`. Android shows "Update this app?"; its answer comes back, so a refusal is said
  in plain words. A different signing key (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`, "signatures do not match")
  says to uninstall Arka once and install from the download page; until the signing key is set up every
  build is signed with a new key, so this is expected. "Use Android's installer screen" retries the older
  way for phones where the package installer fails. The manifest's provider, receiver and the install
  permission come from `tool/platforms.sh`.
- Windows: `arka-windows.zip` is downloaded (its size checked), unpacked with `package:archive` into
  "Arka update N" beside the app's folder (the temporary folder when that cannot be written), and a small
  script (`%TEMP%\arka-update-N.cmd`) is started. Arka closes; the script opens its own small window, waits
  for Arka's process to end, copies the new build over the app's folder with `robocopy` (so shortcuts keep
  working; the data is in the user's AppData, not the folder), starts the new Arka, deletes the unpacked
  copy and writes "ok N" or "failed N" to `update_result.txt` in Arka's support folder. The next Arka reads
  it once: "Arka is now Build N", or, on failure, what to do by hand.

## Not here yet

- Release notes beyond the build number are not shown.
- A PC where Arka sits in a folder Windows protects (Program Files) cannot update itself: the message says
  to replace the folder by hand once.
