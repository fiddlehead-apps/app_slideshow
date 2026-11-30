# Sola Slideshow Blueprint

## System Overview

Sola Slideshow (German name: Sola Diashow) is the native version of the Folder Slideshow
web app (`../webapp_slideshow`). It plays every image of a folder, of an album in Photos,
or of photos/files picked one by one as a full-screen slideshow. SwiftUI, no
dependencies, iPhone, iPad and Mac (Mac Catalyst), iOS 18 and later, English and German.

- No server and no account. Images never leave the device unless the user turns on
  iCloud sync, which is off by default and goes to the user's own private CloudKit
  database.
- Folders and albums play straight from Files or Photos. A slideshow can keep downsized
  copies on the device; picked single photos/files always do.
- Every slideshow started lands in "Your slideshows" with its own settings. A slideshow's
  "…" menu can hide it; hidden slideshows are under the "Hidden" row on the start screen.
  Hiding and opening them ask for Face ID, Touch ID or the device passcode every time
  (design: `docs/designs/visible-entry-hidden-slideshows.md`, shared rules:
  `../sola-common/hidden-items.md`).

```text
SolaSlideshowApp ─ RootView (one per window)
   ├─ StartView / ShowRow / HelpView ──┐
   └─ PlayerView ─ Player ─────────────┤
                                       ▼
                               Library.shared ── CopyQueue
                         ┌──────────┼──────────────┐
                    Images/Bookmark  PhotoAlbums   CloudSync (CKSyncEngine, opt-in)
                    (Files, ImageIO) (PhotoKit)    private DB, zone "Slideshows"
                         │
              Application Support/Slideshows/ (library.json, <id>/NNNNNN.img, thumb.jpg)
```

## Local Interface & Invariants

`build.sh` builds, installs and checks the app (`./build.sh --help` prints the usage):

| Call | Does |
| --- | --- |
| `./build.sh` | Release build for the iPhone and install it, plus the Mac app into `~/Applications` |
| `./build.sh --no-mac` | iPhone only |
| `./build.sh --no-install` | build without installing |
| `./build.sh --install-only` | install the last build (excludes `--no-install`) |
| `./build.sh --sim` | Debug build for the iOS simulator, no signing |
| `./build.sh --test` | unit tests on an iPhone simulator of the newest installed iOS |
| `./build.sh --mac-check` | Debug build for Mac Catalyst, no signing |
| `./build.sh --icloud` | adds `SOLA_ICLOUD=YES` (needs a paid team) |
| `./build.sh --testflight` | archives with iCloud and uploads to App Store Connect: the iPhone/iPad app, and the Mac app unless `--no-mac` |

- Environment: `DEVICE_ID` (default: the one paired physical iPhone; fails if there are
  none or several), `TEAM_ID` (passed as `SOLA_TEAM`), `BUILD_DIR` (default
  `/tmp/sola-build`, shared with `../build-sola-apps.sh`), `BUILD_NUMBER` for
  `--testflight` (default: date and time as `YYYYMMDDHHMM`, so each upload is higher).
- `--testflight` signs automatically with `-allowProvisioningUpdates`; Xcode creates the
  distribution certificate and profile if needed, so the team's account must be signed in
  to Xcode. Both platforms share the app record and the build number. The export options
  are written to `$BUILD_DIR/slideshow-export-options.plist` (`[build.sh:testflight_upload]`).
- Builds and logs stay outside `~/Documents`: iCloud Drive adds file attributes there that
  break code signing (`[build.sh:OUT]`).
- Each step logs to `$BUILD_DIR/slideshow-*.log` and prints only errors; the exit code is
  1 if any step failed, 2 for bad arguments (`[build.sh:step]`).
- `--test` prints how many tests passed and fails when the log shows no test results, so a
  green run cannot mean "found no tests" (`[build.sh:test]`).
- If signing hits the Personal Team limit of 10 new App IDs per 7 days, the script says so
  (`[build.sh:step]`).

### Building and running

- `Config/Config.xcconfig` sets the bundle ID prefix (`eu.fiddlehead.sola`, app ID
  `eu.fiddlehead.sola.slideshow`), the team (`SOLA_TEAM = Z4Z62632W2`, a paid individual
  membership) and `SOLA_ICLOUD = NO`. Local overrides go into `sola-local.xcconfig` next to
  the repos (not in git), which every Sola app reads, for example:

  ```text
  SOLA_TEAM = <team ID>
  SOLA_ICLOUD = YES
  ```

- Apps signed with a free Personal Team (for your own copy) run for 7 days; then build
  and install again (saved slideshows stay). On the iPhone, trust the profile once
  (*Settings › General › VPN & Device Management*) and turn on *Developer Mode*.
- iCloud sync needs a paid team: the Personal Team cannot sign iCloud and push. With
  `SOLA_ICLOUD = NO` the app builds without iCloud entitlements and its iCloud switch says
  that this build does not sync. Before TestFlight or the App Store, deploy the CloudKit
  schema to Production in the CloudKit Console. The Development schema only exists once a
  development-signed build (`./build.sh --icloud`) has synced: turn on sync and save a copy
  of a *folder* slideshow, so `Defaults`, `Show` (including `folder`) and `Image` are created
  with all their fields. Deploy again whenever a record gains a field.
- The Mac app is the same target. Without iCloud it is signed to run locally (no account,
  no 7-day limit, only on the Mac that built it). It runs in the App Sandbox: it may open
  what the user picks, keep folder bookmarks and read the Photos library; only the iCloud
  build may use the network (`Config/SolaSlideshow-Mac*.entitlements`). User-selected
  files need `com.apple.security.files.user-selected.read-write` even though the app only
  reads: with the read-only entitlement the Mac Catalyst document picker can't pass the
  pick on, and choosing a folder does nothing. Its data lives in
  `~/Library/Containers/eu.fiddlehead.sola.slideshow/Data/Library/Application Support/eu.fiddlehead.sola.slideshow/Slideshows`.
- Translations: export or import XLIFF with `xcodebuild -exportLocalizations` /
  `-importLocalizations` on `SolaSlideshow.xcodeproj`, or add a language under *Project ›
  Info › Localizations* and translate in the string catalog.
- App icon: `python3 tools/make_icon.py` (needs Pillow).

## Subdirectories & System Boundaries

- SolaSlideshow: [./SolaSlideshow/README.md](./SolaSlideshow/README.md) – the app:
  screens, player, `Library` (list, copies, copy queue), sources (Files, Photos), iCloud
  sync, string catalogs.
- tools: [./tools/README.md](./tools/README.md) – `make_icon.py`, regenerates the 1024 px
  app icon.
- SolaSlideshowTests – unit tests (Swift Testing): decoding of old lists (`Models`),
  `Show.merged`, `CopyQueue`, `Library.match`, `Unlock.outcome`, `Timeout.run`. No contract file (tests only).
- Config – `Config.xcconfig` (bundle ID, team, iCloud switch), `SolaSlideshow-Info.plist`
  (`SolaCloudKitContainer`), entitlements for iCloud and the Mac sandbox. No source code.
  `SolaSlideshow-Info.plist` always declares `UIBackgroundModes = remote-notification`,
  also in builds without iCloud.
- appstore – App Store `metadata.md` and screenshots (`de`, `en`). No source code.
- SolaSlideshow.xcodeproj – project and the shared `SolaSlideshow` scheme.
- `.github/workflows/build.yml` – on every push that touches the app: `./build.sh --sim`,
  `--test` and `--mac-check` on a `macos-26` runner; nothing is signed or uploaded.

## Global Invariants

- Apple frameworks only; Swift 6 with main-actor default isolation (`project.pbxproj`).
- iCloud is off unless both the build (`SOLA_ICLOUD = YES`) and the user turn it on. Only
  slideshows with a copy sync; folder bookmarks, paths and album IDs stay on the device.
- Copies are the same on every device (longest edge 2732 px) and are excluded from device
  and iCloud backups; iCloud sync is the way to move them to another device.
- `library.json` is backed up at every start. If neither it nor the backup can be read,
  nothing is written while the device is locked; afterwards the unreadable file is kept as
  `library.damaged.json`.
- Hiding a slideshow and opening the hidden list ask for Face ID/Touch ID or the device
  passcode every time; there are no secret gestures. Going to the background closes the
  hidden list and a hidden slideshow that is playing (on the Mac: hiding the app or
  minimizing a window, not switching apps or desktops). On iPhone and iPad hidden content is covered in the app switcher.
  Messages outside the hidden list never show a hidden slideshow's name.
- English is the source language; every UI string goes through the string catalogs.

## Global Side Effects

- Application Support `Slideshows/` folder (list, copies, thumbnails, sync state).
- `UserDefaults`: `settings-v1`, `settings-modified`.
- Files and Photos access chosen by the user; Photos asks for full-library read access for
  albums (`NSPhotoLibraryUsageDescription`).
- CloudKit private database, zone `Slideshows`, when sync is on.
- `build.sh`: writes to `$BUILD_DIR`, installs to the paired iPhone and to
  `~/Applications`.
- `tools/make_icon.py`: overwrites the app icon PNG.

## System Verification

- Run: `./build.sh --test`
- Also: `./build.sh --sim` and `./build.sh --mac-check` (the same three steps as CI).
