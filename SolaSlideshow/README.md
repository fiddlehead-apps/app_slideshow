# SolaSlideshow (app target)

## Overview

The SwiftUI app: iPhone, iPad and Mac (Mac Catalyst), iOS 18 and later, Apple
frameworks only. It plays every image of a folder in Files, of an album in Photos,
or of photos/files picked one by one as a full-screen slideshow. Every slideshow
started lands in a list (`Library`), which can keep downsized copies of the images
on the device and, when the user turns it on, sync slideshows that have a copy
through the user's private iCloud database (`CloudSync`).

The target builds with `SWIFT_VERSION = 6.0` and
`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (`project.pbxproj`), so every type
without an annotation runs on the main actor. `Models.swift`, `CopyQueue`,
`PhotoAlbums`, `SourceItem` and `FolderAccess` are declared `nonisolated`.

| Layer | Files |
| --- | --- |
| Entry and screens | `SolaSlideshowApp.swift`, `StartView.swift`, `ShowRow.swift`, `HelpView.swift` |
| Hidden slideshows | `Hidden.swift` (unlock, Hidden row, hidden list) |
| Playback | `Player.swift`, `PlayerView.swift` |
| List and copies | `Library.swift`, `CopyQueue.swift`, `Models.swift` |
| Sources | `Images.swift` (files, folders, bookmarks, ImageIO), `Albums.swift` (PhotoKit) |
| iCloud | `CloudSync.swift`, `CloudSyncToggle.swift` |
| Look | `Theme.swift`, `LineArt.swift`, `Assets.xcassets` |
| Debug only | `DemoData.swift` |
| Resources | `Localizable.xcstrings`, `InfoPlist.xcstrings`, `PrivacyInfo.xcprivacy`, `container-migration.plist` |

## Interface

### Entry and screens

- `[SolaSlideshowApp.swift:SolaSlideshowApp]` – `@main` app; one `WindowGroup { RootView() }`;
  `init` calls `DemoData.seedIfRequested(Library.shared)` in DEBUG builds only.
- `[SolaSlideshowApp.swift:RootView]` – one per window: a `NavigationStack` with
  `StartView` that pushes `HiddenView`, the `PlayerView` above it, the `HelpView` and
  `AlbumPicker` sheets, `.fileImporter` (one folder, or several images), `.photosPicker`
  and the no-passcode alert; owns its own `Player(library: .shared)` and the window's
  hidden session (`hiddenOpen`). All its methods are private:
  - `pick` is ignored while a source is being read, and closes an open player first.
  - `openSaved` is ignored while the player is open or a source is being read. It reads
    the folder or album (`library.source(of:ask: true)`, then `library.opened`) when the
    slideshow does not play from its copy; otherwise it needs `saved > 0`, calls
    `markPlayed` and plays the stored copies.
  - `openHidden` and `hide` authenticate through `authenticate(_:then:)`.
  - Picked photos/files get the name "Photos, <day month>".
  - A Files pick that fails or arrives empty shows an error instead of doing nothing
    (`handleImport`).
- `[StartView.swift:StartView]` – start screen: pick buttons (disabled while waiting), wait
  card, message line (`message`, else `library.notice`), list of visible slideshows
  (`library.list(hidden: false)`), the `HiddenRow`, the privacy line. Nested `Message` and
  `Waiting`. `[StartView.swift:WaitCard]` is shared with `HiddenView`.
- `[ShowRow.swift:ShowRow]` – one list entry: thumbnail, name, subtitle, a "…" menu, the
  *Delete copy* line. The menu, also offered on a long press: Rename, Update copy (only for
  a finished copy of a folder or album), Hide (`onHide`) or, with `inHidden`, Unhide, and
  Delete (asks first). A tap opens the slideshow.
- `[HelpView.swift:HelpView]` – help sheet, `init(library:)`; embeds the `CloudSyncToggle`.
- `[Hidden.swift:Unlock]` – `run(reason:) async -> Outcome` (`unlocked`, `cancelled`,
  `unavailable`) with `.deviceOwnerAuthentication`; `outcome(for:)` maps an error.
- `[Hidden.swift:HiddenRow]` – the start screen's fixed entry to the hidden list.
- `[Hidden.swift:HiddenView]` – the hidden list: wait card, message line, rows with
  `inHidden: true`, copy usage.

### Playback

- `[Player.swift:Player]` – `@Observable` playback state of one slideshow.
  - Actions: `start(_:label:showID:settings:)`, `close()`, `go(_:)`, `togglePlay()`,
    `showUI()`, `toggleUI()`, `change(_:)` (settings), `setCopy(_:)`, `updateCopy()`.
  - State: `isOpen`, `showID`, `order`, `pos`, `current`, `settings`, `playing`,
    `loading`, `uiVisible`, `noMatches` (no image fits the orientation filter),
    `copyProblem`, `runningSince`; settable `sheetOpen` (stops the clock and shows the
    controls) and `onFailure`.
  - Texts and lookups: `progress(at:)`, `countText` ("3 of 80   name"), `savingText`,
    `show`, `displayLabel`.
  - Nested `Source` (`.items([SourceItem])` or `.stored(id:count:)`) and `Slide`.
- `[PlayerView.swift:PlayerView]` – full-screen player with gestures, controls, progress
  bar and the settings sheet.
- `[PlayerView.swift:PickKind]` – `folder`, `album`, `photos`, `files`; handled by
  `RootView.pick`. `[PlayerView.swift:PickPhotosOrFilesMenu]`, `[PlayerView.swift:RoundButton]`.

### List and copies

- `[Library.swift:Library]` – `@Observable` singleton `Library.shared` (private `init`).
  - Reading: `shows`, `list(hidden:)` (newest `lastPlayed` first), `show(_:)`,
    `usage(hidden:)`, `thumb(for:)`, `shapes(_:count:)`, `imageURL(_:_:)`,
    `directory(for:)`, `saving`, `queue`, `queued`, `isBusy`, `isDownloading(_:)`, `notice`,
    `hiddenNotice`, `report(_:for:)`.
  - Adding and opening: `add(_:name:origin:)`, `static match(_:in:)`,
    `source(of:ask:) -> Result<[SourceItem], SourceError>`, `opened(_:_:)`,
    `explain(_:for:)`. Nested `Origin` (`.picked`, `.folder(URL)`, `.album(String)`),
    `SourceError` (`.noAccess`, `.gone`), `Saving`.
  - Editing: `rename(_:to:)`, `setHidden(_:_:)`, `markPlayed(_:)`, `setSettings(_:_:)`,
    `defaults`.
  - Copies: `setCopy(_:_:)`, `updateCopy(_:)`, `recopy(_:_:)`, `deleteCopy(_:)`,
    `delete(_:)`, `deletingMeans(_:)`, `deletingCopyMeans(_:)`.
  - iCloud: `cloud: CloudSync`; `extension Library: CloudSyncStore` with the statics
    `defaultsRecord`, `imageRecord(_:_:)`, `records(_:images:)`.
- `[CopyQueue.swift:CopyQueue<Job>]` – FIFO that lets one slideshow copy at a time:
  `add(_:_:)`, `start()`, `finished()`, `remove(_:)`, `waiting`, `running`, `isEmpty`.
- `[Models.swift:Show]` – a list entry (`id`, `name`, `folder`, `album`, `bookmark`,
  `path`, `copy`, `count`, `saved`, `bytes`, `done`, `hasThumb`, `settings`, `hidden`,
  `names`, `created`, `updated`, `lastPlayed`, `modified`, `content`); `hasReference`,
  `playsFromCopy`, `static newID()`, `static merged(_:id:with:)`,
  `init(id:name:folder:count:settings:)`.
- `[Models.swift:ShowSettings]` – `interval`, `shuffle`, `fill`, `fade`, `progress`,
  `orientation`; `intervals`, `intervalRange`, `intervalLabel(_:)`.
- `[Models.swift:OrientationFilter]` (`allows(_:)`), `[Models.swift:ImageShape]`
  (`init(width:height:)`), `[Models.swift:RemoteShow]`, `[Models.swift:Format.bytes(_:)]`.

### Sources

- `[Images.swift:SourceItem]` – `.file(URL, name:, access:)`, `.photo(PhotosPickerItem)`,
  `.asset(String)`; `data()`, `data(timeout:)`.
- `[Images.swift:Images]` – `scan(folder:access:)`, `items(fromFiles:)`,
  `display(data:maxPixel:)`, `display(url:maxPixel:)`, `shapes(of:)`,
  `shrink(_:maxEdge:wantThumb:)`, `extensions`, `copyEdge`, `displayEdge`;
  `UIImage.shape`.
- `[Images.swift:Bookmark]` – `make(_:)`, `open(_:) -> Opened?` (`url`, `access`, and
  `fresh`, a new bookmark when the old one is stale), `path(_:)`;
  `[Images.swift:FolderAccess]` holds a security-scoped URL; `[Images.swift:ImageError]`.
- `[Albums.swift:PhotoAlbums]` – `access(ask:) -> Access` (`.full`, `.limited`,
  `.denied`), `load() -> Sections` (`library`, `mine`, `shared`, `types`),
  `contents(ofFolder:)`, `items(inAlbum:)`, `data(forAsset:)`, `cover(_:side:)`,
  `noAccessText`; `[Albums.swift:PhotoAlbum]`; `[Albums.swift:AlbumPicker]` sheet.

### iCloud

- `[CloudSync.swift:CloudSync]` – wraps `CKSyncEngine`.
  - Static: `containerID` (Info.plist `SolaCloudKitContainer`), `isAvailable`.
  - State: `isOn`, `status` (`off`, `syncing`, `upToDate`, `problem(String)`), `lastSync`.
  - Calls: `attach(_:)`, `turnOn()`, `turnOff(deleteFromICloud:) -> Bool`, `syncNow()`,
    `changed(_:)`, `deleted(_:)`, `knows(_:)`, `recordID(_:)`.
- `[CloudSync.swift:CloudSyncStore]` – protocol the store implements:
  `record(for:existing:)`, `merge(_:) -> Bool`, `remove(_:)`, `allRecordNames()`,
  `didApplyChanges()`.
- `[CloudSyncToggle.swift:CloudSyncToggle]` – the iCloud switch. Turning it off asks
  *Keep data in iCloud* or *Delete data from iCloud*; the status line reads "Syncing…",
  "Not synced" with the problem, or the last sync time. Builds without iCloud show "Off"
  and say that this build can't sync.

### Look and debug

- `[Theme.swift:Color]` statics (`bg`, `surface`, `ink`, `muted`, `line`, `accentInk`,
  `danger`, `sun`, `switchOn`), `Color(hex:)`, `[Theme.swift:BigButtonStyle]`.
- `[LineArt.swift:LineArt]`, `[LineArt.swift:PrintsIllustration]`,
  `[LineArt.swift:Path.addFiddlehead(at:heading:radius:turns:left:)]` – the icon's line
  art, drawn in 1024 px icon coordinates.
- `[DemoData.swift:DemoData.seedIfRequested(_:)]` – `#if DEBUG` only. With the launch
  argument `-demoData YES` and an empty visible list, it adds the folders
  `Documents/Demo/{Abend,Sommer,Landschaften}` one after another as `.picked`
  slideshows, with German names when the language is `de`.

## Invariants

### List and storage

- One `Library.shared` for all windows; each window has its own `Player`
  (`[SolaSlideshowApp.swift:RootView.library]`).
- The list loads entry by entry (`Lossy<Show>`), so one undecodable entry does not discard
  the rest (`[Library.swift:read]`).
- A readable `library.json` is copied to `library.backup.json` at start. A damaged one
  falls back to the backup and is moved to `library.damaged.json`. If neither file can be
  read (for example before the first unlock), the list is "blocked": nothing is written
  while protected data is unavailable; on the next save it is read again and merged if it
  has become readable, otherwise set aside as `library.damaged.json` and replaced
  (`[Library.swift:loadList, persist]`).
- Unlisted folders in `Slideshows/` are deleted only when older than `7 * 86_400` s, and
  only after `library.json` itself loaded with every entry. If any entry couldn't be
  decoded (damaged, or from a newer version), no folder is deleted and the list as it was
  is kept as `library.damaged.json` (`[Library.swift:loadList, removeLeftovers]`).
- `Show` decoding is backward compatible: `copy` defaults to `true` (entries from before
  optional copies), `modified`/`content` to `.distantPast`; only `id` and `name` are
  required (`[Models.swift:Show.init(from:)]`).
- `ShowSettings` defaults: `interval 5`, `shuffle false`, `fill false`, `fade true`,
  `progress true`, `orientation .all`. Decoding falls back per key, an unknown orientation
  becomes `.all`, and an `interval` outside `1...86_400` resets to `5`
  (`[Models.swift:ShowSettings]`).
- Names are trimmed, empty names are ignored, at most 60 characters are kept
  (`[Library.swift:rename]`).
- Show IDs contain no `-` (`[Models.swift:Show.newID]`: base 36 of milliseconds plus 6
  UUID characters); record names rely on this (`[Library.swift:RecordName]`).

### Picking and matching

- Folder scans are recursive, skip hidden files and folders (except iCloud placeholders
  `.Name.ext.icloud`), keep only `Images.extensions`, and sort by relative path with
  `localizedStandardCompare` ("img2" before "img10") (`[Images.swift:Images.collect]`).
  Single files are filtered the same way and sorted by file name
  (`[Images.swift:Images.items(fromFiles:)]`).
- Albums use images only (`mediaType == image`) in the order of Photos. Albums without
  images are left out; a folder is left out only when it has no child collections, and its
  `count` is the number of children (`[Albums.swift:PhotoAlbums]`). The Photos prompt
  appears only for `.notDetermined`; with limited access the picker shows a note with
  *Open Settings* instead of albums (`[Albums.swift:AlbumPicker]`).
- A pick reopens an existing visible slideshow: folders match by canonical path
  (`Bookmark.path`), by folder name only for entries with neither `path` nor `album`;
  albums by `localIdentifier`; `.picked` never matches; hidden slideshows never match
  (`[Library.swift:match]`).
- A stale folder bookmark is replaced by the fresh one from `Bookmark.open`
  (`[Library.swift:source]`).
- New slideshows take `defaults` with `orientation = .all`
  (`[Library.swift:add]`, `[Player.swift:change]`).
- `.picked` slideshows, and folders without a bookmark, always keep a copy
  (`[Library.swift:add]`). `playsFromCopy == copy && (done || !hasReference)`
  (`[Models.swift:Show.playsFromCopy]`).
- Image shapes: within 2 % counts as square; `OrientationFilter.portrait`/`.landscape`
  allow only that exact shape, `.all` allows everything (`[Models.swift:ImageShape, OrientationFilter]`).

### Copies

- One slideshow copies at a time; picking the one that is copying cancels and restarts it;
  an ID already waiting moves to the end (`[CopyQueue.swift:add]`, `[Library.swift:startCopy]`).
- Copies are JPEG at quality 0.86 with the longest edge at most `Images.copyEdge = 2732`;
  originals at or below that size in JPEG/PNG/GIF/WebP are kept as they are; transparency
  is drawn on black. Thumbnails are 168 px center-cropped squares at JPEG 0.8
  (`[Images.swift:Images.shrink]`).
- Each image read times out after `readTimeout = .seconds(180)` and is skipped
  (`[Library.swift:readTimeout]`). `Timeout.run` returns on time even when the read doesn't
  react to cancellation; the read is cancelled and left to end on its own
  (`[Images.swift:Timeout]`). A file read cancelled after access was granted stops before
  reading (`[Images.swift:coordinatedRead]`). Running out of space stops the copy.
- When no image could be read, or storage is full: a slideshow with a folder or album drops
  its copies and plays from the source. One without a source is removed if nothing was
  saved, and otherwise keeps what was saved (`done = false`, "Only 37 of 100 images were
  saved") (`[Library.swift:run]`).
- Slideshows without a copy still get a `thumb.jpg`, from the first readable of the first
  8 images (60 s each); dropping a copy keeps it (`[Library.swift:refreshThumb, dropCopies]`).
- Unfinished copies of folder/album slideshows restart at launch only if the source opens
  without asking (`[Library.swift:resumeCopies]`).

### iCloud

- Sync is possible only when Info.plist `SolaCloudKitContainer` is set, which
  `Config/Config.xcconfig` does only with `SOLA_ICLOUD = YES`
  (`[CloudSync.swift:CloudSync.isAvailable]`). It is off by default; while off there is
  no engine, account check or push registration. `turnOn()` needs `attach(_:)` first and
  starts from a clean sync state.
- Private database only, one record zone `"Slideshows"` (`[Library.swift:init]`).
  Record types `Show` (named by show ID), `Image` (`"<show>-<index>"`, file as `CKAsset`)
  and `Defaults` (`"defaults"`) (`[Library.swift:record(for:existing:)]`).
- Only slideshows with a copy sync. `name`, `folder`, `names`, `settings`, `hidden` go in
  `encryptedValues`; the bookmark, `path` and `album` never leave the device; `names` is
  dropped above 400 000 bytes (`[Library.swift:record(for:existing:)]`).
- Image records are sent when a copy run ends; image records above the new `saved` count
  are deleted (`[Library.swift:run]`). The `Show` record is sent with every edit of a copy
  slideshow (rename, hide, settings, played), also while its copy is still running
  (`[Library.swift:edit]`). At launch, slideshows with copies that iCloud doesn't know yet
  are queued (`[Library.swift:queueUnsent]`).
- Turning a copy off, or deleting it, deletes its records from iCloud when this device
  knows them, or when sync is on and the slideshow has a copy, so records another device
  uploaded before this one could fetch them don't bring it back (`[Library.swift:mayBeInICloud]`).
  A deletion that came from iCloud is not sent back.
- The first upload after turning sync on happens only after a successful fetch, so records
  already in iCloud are not uploaded again. It is queued after `syncNow`'s fetch or after the
  first fetch the engine makes on its own, whichever comes first
  (`[CloudSync.swift:queueFirstUpload, firstUploadPending]`).
- Conflicts: the newer side wins, separately for details (`modified`: name, settings,
  hidden, created, lastPlayed) and images (`content`: folder, names, count, done); a local
  bookmark keeps the local folder; the result always has `copy = true`, so a local
  slideshow without a copy that receives a record becomes a copy slideshow
  (`[Models.swift:Show.merged]`). `Defaults` compare with `settings-modified`
  (`[Library.swift:merge]`).
- Accepted limit: because of that rule, a copy turned off here while another device changes
  the slideshow can come back as an empty copy, if this device fetches the other record
  before its own deletion has gone out.
- A remote deletion keeps the slideshow without its copy if this device has the folder or
  album. If its copy is being made, the cleanup waits until the copy task has stopped
  (`[Library.swift:remove, applyRemoteRemoval]`).
- Send batches stop at 200 records or 20 records with an asset
  (`[CloudSync.swift:nextRecordZoneChangeBatch]`).
- Send errors: `serverRecordChanged` merges (and fetches the record again in full if the
  winning server record came without its asset file); `zoneNotFound` recreates the zone;
  `unknownItem` sends again; network, rate-limit and auth errors are left to the engine
  (`[CloudSync.swift:handleSent]`). Status: network-type errors and `zoneBusy` →
  "Waiting for a connection to iCloud.", `quotaExceeded` → "Your iCloud storage is full."
  (`[CloudSync.swift:report]`).
- Sign-out, account switch or a deleted zone turn sync off without deleting local data;
  `.encryptedDataReset` uploads everything again (`[CloudSync.swift:handleEvent]`).
- `turnOff(deleteFromICloud: true)` deletes the zone; if that fails, it returns `false`
  and sync stays on with a problem status (`[CloudSync.swift:turnOff]`).

### Playback

- The advance timer runs only while open, playing, not loading, no sheet open, there are
  matches and more than one image; a paused image keeps its elapsed time
  (`[Player.swift:shouldRun, updateClock]`).
- Controls hide after `.seconds(3)`, only while playing and with no sheet open
  (`[Player.swift:showUI]`).
- Gestures: a swipe needs `|dx| > 50` and `|dx| > |dy|`; a tap (movement under 14 pt) in
  the left 28 % goes back, in the right 28 % forward, in the middle toggles the controls.
  Keys: ← → Space Esc; Return closes the settings sheet (`[PlayerView.swift]`).
- Images are decoded at most to `Images.displayEdge` (`min(6016, max(1600, screen))`);
  one image is preloaded in the current direction (`[Player.swift:image(for:), preload]`).
- A late async load is dropped unless its token is current (`[Player.swift:token]`).
- Unreadable images are skipped; if none can be opened, the player closes and reports
  through `onFailure`. If no image fits the orientation filter, it stays open in the
  `noMatches` state (`[Player.swift:show, finishOrder]`).
- Turning a copy off, or updating it, while playing from it first switches playback to the
  folder or album (`[Player.swift:setCopy, updateCopy]`). Accepted limit: only the window
  that does it switches. Another window playing the same slideshow from its copy loses the
  images while the copy is made again (Update copy from a row's menu, or picking the same
  folder again). The copy switch in the settings
  sheet appears only for folders and albums; turning on 1000 images or more, and turning
  off a copy iCloud knows (it disappears from other devices), ask first
  (`[PlayerView.swift:SettingsSheet]`).

### Hidden slideshows

These follow the shared principles in `../sola-common/hidden-items.md`; the design is
`docs/designs/visible-entry-hidden-slideshows.md`.

- No gestures: a tap opens a slideshow at once; hiding is in the "…" menu, and the
  hidden list behind the `HiddenRow`, which is always on the start screen and never
  changes with the data (`[StartView.swift]`, `[Hidden.swift:HiddenRow]`).
- Opening the hidden list and Hide each ask every time (`[SolaSlideshowApp.swift:authenticate]`):
  one prompt at a time (`unlocking`); a success after the app went to the background is
  dropped (`lockGeneration`); `unavailable` (no passcode) shows the alert "Hidden slideshows
  need a passcode"; `cancelled` shows nothing. Unhide in the open hidden list doesn't ask.
- The window's hidden session is `hiddenOpen`, true only while `HiddenView` is pushed after
  a successful unlock. Each window has its own.
- Leaving the app closes a playing hidden slideshow and pops the hidden list
  (`[SolaSlideshowApp.swift:lockHidden]`). On iPhone and iPad that is going to the
  background (only `.background`, so the Face ID prompt itself doesn't count). On the Mac a
  full-screen window on another desktop is in the background too, so there it is only
  AppKit's `NSApplicationDidHideNotification` (Cmd-H) or `NSWindowDidMiniaturizeNotification`;
  the latter doesn't say which window, so minimizing any window locks all of them.
- A slideshow that is hidden while it plays in a window whose hidden list isn't open
  closes, wherever it was hidden (`playsHiddenWhileLocked`).
- Closing a slideshow started in the hidden list returns to the hidden list, because the
  player sits above the navigation stack.
- The black cover: on iPhone and iPad while the scene isn't active and hidden content is
  shown; on the Mac only in the background, so switching apps doesn't cover a slideshow
  (`coversHiddenContent`).
- Errors from opening a hidden slideshow leave out its name (`[Library.swift:explain]`).
  Notices about a hidden slideshow's copy (storage full, images unreadable, Update copy
  failed) go to `hiddenNotice` through `Library.report(_:for:)` and appear only in the
  hidden list, which clears them when it closes. After Hide, the start screen says
  "Slideshow hidden. Find it under Hidden.".
- Picking the folder or album of a hidden slideshow adds a visible one (`Library.match`).
- Known limit: hidden is part of a slideshow's details in iCloud, so a play or rename on a
  device that hasn't synced yet can undo a Hide made elsewhere (`[Models.swift:Show.merged]`).

### Strings

- All UI text is in `Localizable.xcstrings` (English is the source language and the key;
  German translated); the app name and the Face ID and Photos usage texts are in
  `InfoPlist.xcstrings`. New text belongs in `Text`/`Button`/`Label` literals or
  `String(localized:)`, and plurals use catalog variants.
- Existing exceptions that join localized pieces: the row summary with the symbolic key
  `summary.separator` (`[ShowRow.swift:subtitle]`), `countText` (`[Player.swift]`) and the
  wait-card timer (`[StartView.swift:WaitCard]`).

## Side Effects

- **Disk** (Application Support, on Mac Catalyst below a folder named after the bundle ID
  inside the sandbox container; `[Library.swift:init]`):
  - `Slideshows/` – created at start, `isExcludedFromBackup = true`.
  - `Slideshows/library.json` (atomic), `library.backup.json`, `library.damaged.json`
    (`[Library.swift:persist, loadList, setListAside]`).
  - `Slideshows/<id>/000000.img…` (`%06d`) and `thumb.jpg`; the folder is deleted and
    recreated before copying; images from iCloud are cloned in (`[Library.swift:run, write, merge]`).
  - `Slideshows/<id>/shapes.json` (atomic) (`[Library.swift:shapes]`).
  - `Slideshows/CloudSync.json` – sync state, atomic (`[CloudSync.swift:persist]`).
  - `library.json`, image and thumbnail files and `CloudSync.json` use
    `.completeFileProtectionUntilFirstUserAuthentication`; `shapes.json` has no explicit
    protection class.
- **UserDefaults**: `settings-v1` (defaults for new slideshows), `settings-modified`
  (`[Library.swift]`); `demoData` read in DEBUG (`[DemoData.swift]`).
- **Background time**: `beginBackgroundTask(withName: "Saving copies")` while copies run
  (`[Library.swift:keepRunningInBackground]`).
- **Screen**: `start` sets the app-wide `isIdleTimerDisabled = true`, `close` sets it to
  `false`, also when another window is still playing (`[Player.swift:start, close]`).
- **Files and folders**: security-scoped access (`FolderAccess`), bookmarks (read-only and
  security-scoped on Mac Catalyst), `NSFileCoordinator` reads that download iCloud Drive
  files (`[Images.swift]`).
- **Photos**: `requestAuthorization(for: .readWrite)` when asked; image requests with
  `version = .current` (edits included) and `isNetworkAccessAllowed = true` (iCloud
  Photos downloads), cancelled with their task; opens the Settings URL for limited access
  (`[Albums.swift]`).
- **Authentication**: `LAContext.evaluatePolicy(.deviceOwnerAuthentication)`
  (`[Hidden.swift:Unlock.run]`).
- **CloudKit** (only when sync is on): `accountStatus()`, `CKSyncEngine` fetch/send on the
  private database, zone deletion on turn-off with "delete from iCloud",
  `registerForRemoteNotifications()`; `syncNow()` each time the scene becomes active,
  including after Control Center or a system alert (`[CloudSync.swift]`,
  `[SolaSlideshowApp.swift:RootView.body]`).
- **Migration**: `container-migration.plist` tells macOS to move
  `${ApplicationSupport}/eu.fiddlehead.sola.slideshow` and the preferences plist into the
  sandbox container on first start.

## Verification

- Run: `./build.sh --test` (unit tests in `SolaSlideshowTests/`: `Show` and
  `ShowSettings` decoding including old lists, `hasReference`/`playsFromCopy`,
  `ImageShape` and `OrientationFilter.allows`, `Show.merged`, `CopyQueue`,
  `Library.match`, `Unlock.outcome`, `Timeout.run`).
- Compile checks: `./build.sh --sim` (iOS simulator) and `./build.sh --mac-check`
  (Mac Catalyst), both without signing.
