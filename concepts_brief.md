# Visible entry to hidden slideshows

* **Author:** Christoph Schneider
* **Date:** 2026-11-28

## Overview

Sola Slideshow can hide slideshows, for example private photos. Today both halves of the feature are secret gestures:

- **Hiding:** tap a slideshow five times quickly, then confirm "Hide this slideshow?".
- **Viewing:** tap the privacy line on the start screen, or the "Private" paragraph in Help, five times. Then confirm with Face ID, Touch ID or the device passcode. The hidden list opens as a page inside the Help sheet.

Users won't find these gestures, they feel secretive, and App Review may object to a feature that only a gesture reveals. The review notes (`appstore/metadata.md:131, 135`) currently have to explain them.

This change makes hiding a normal, visible privacy feature, the same way Sola Tracker did for hidden trackers (`../app_tracker/design_draft.md`):

- Both gestures go away. Rows open on the first tap, without today's 300 ms wait for more taps.
- Each row gets a "…" menu with Rename, Hide and Delete. It replaces the pencil and the bin. Hide asks for Face ID, Touch ID or the device passcode every time.
- An always-present "Hidden" row on the start screen opens the hidden list after authentication, every time. It never shows a count.
- Leaving the app closes the hidden list and a hidden slideshow that is playing. On the Mac, only minimizing or hiding the window counts as leaving, not switching to another app.
- iPhone, iPad and Mac are in scope equally.

Motivation: consistency across the Sola apps, and avoiding an App Review objection.

## Analysis

Seven reviewers checked the concept against the code. Their findings, most severe first.

### Some of the concept is already how the app works

- **Picking the folder of a hidden slideshow creates a visible duplicate.** That is today's behavior: `Library.match` skips hidden slideshows (`SolaSlideshow/Library.swift:382-396`), and a test pins it (`SolaSlideshowTests/MatchTests.swift:43-50`). Nothing to build, but it should be written down so nobody "fixes" it.
- **There is no way to create a hidden slideshow directly** today either.
- **The review notes already say "Face ID / Touch ID or the device passcode".** Only the gesture description and the German "verstecken" wording need to change.
- **The hidden flag syncs only for slideshows with a copy.** Folder and album slideshows without a copy never leave the device (`Library.swift:271`).

### 1. Returning to a playing hidden slideshow is not defined

Today the player is never closed or locked. Going to the background only closes the Help sheet (`SolaSlideshowApp.swift:83-87`), and the black cover disappears as soon as the app is active again. "Ask for Face ID on return" leaves several questions open:

- **Pause or keep running?** While the app is away, the slideshow keeps advancing and keeps the screen awake (`Player.swift:93`). A covered slideshow could keep the screen on behind the cover.
- **What does Cancel do?** Stay covered, close the slideshow, or go to the hidden list?
- **A loop risk.** The Face ID prompt itself makes the app briefly inactive. A lock triggered on "not active", or a prompt started on every return to active, would trigger again after its own prompt. Only "went to the background" is a safe trigger.
- **Sheets can't be covered from the window.** The player's settings sheet and its dialogs (`PlayerView.swift:94-104`) would stay visible in the app switcher.
- **It reverses a written rule.** The READMEs say a playing hidden slideshow keeps playing on return. Sola Tracker didn't change its lock either, so "consistency" doesn't argue for this part.

Five of seven reviewers recommend the simplest version: when the app goes to the background and a hidden slideshow is playing, close it (`player.close()`), and close the hidden list. To get back you tap the Hidden row, which already asks for authentication. There is no locked-but-visible state and no Cancel branch. The only cost is the playback position, which closing resets anyway. The alternative is to lock in place: pause, ask once on return, resume on success, close on Cancel.

### 2. "Leaving" on the Mac can't be detected as written

- **Minimizing and hiding** (Cmd-H) most likely put the app in the background. This needs a check on a real Mac.
- **Locking the screen** is not reported to the app. The usual way to hear about it is probably not reachable from a Mac Catalyst app without an AppKit add-on, which the project doesn't have. This is unverified. macOS already asks for the login password after a screen lock.
- **Switching apps may already black out the slideshow.** Today's cover appears whenever the app is not active (`SolaSlideshowApp.swift:52`, `HelpView.swift:89`). If Mac Catalyst reports "inactive" when another app takes focus, a hidden slideshow goes black every time you click elsewhere. That contradicts "not when the app loses focus".

Recommendation: on the Mac, leaving means going to the background, which covers minimizing and hiding. Screen lock is dropped. The cover rule for the Mac is decided separately.

### 3. Where the hidden list lives, and where you land after it

The hidden list is a page inside the Help sheet today (`HelpView.swift:82-84`). It covers itself because nothing in the window can cover a sheet. Opening a hidden slideshow closes the sheet, and closing the slideshow lands on the start screen, so every further slideshow needs a new authentication. Sola Tracker keeps you in the hidden area instead.

Two ways to move it to the start screen:

- **Push inside a navigation stack around the start screen.** This mirrors the tracker. The existing window cover then works, and since the player sits above the stack, closing a slideshow lands back on the hidden list. Help sheds its unlock state and its cover.
- **A separate sheet** with its own navigation and its own cover. This means fewer changes to the start screen, but sheets are harder to cover.

Either way, `HiddenView` and `Unlock` move out of `HelpView.swift`.

### 4. Nothing owns the "unlocked" state, and windows share data

"Unlocked" is spread across the Help sheet's state and `showsHiddenContent` today (`SolaSlideshowApp.swift:93-97`). On iPad and Mac, each window has its own start screen, player and app state, but all windows share one library:

- Minimizing window A doesn't lock window B's hidden list.
- Hiding a slideshow in window A while window B plays it turns B's playback into hidden content, without B ever asking for authentication.

Recommendation: one "hidden session" per window, locked or unlocked, which only going to the background resets. The hidden list and the playing slideshow both check it, and whether a slideshow is hidden is always read live from the library.

### 5. The unlock needs three results and a few guards

`Unlock.run()` returns `false` both when there is no passcode and when the user cancels (`HelpView.swift:6-11`). Without telling these apart, the no-passcode message would also appear after every cancel, and Hide on a device without a passcode would silently do nothing. A reviewer would read that as broken. What's needed:

- **Three results:** unlocked, cancelled or failed (silent), unavailable (shows the message). Only "no passcode set" counts as unavailable.
- **One prompt at a time.**
- **Late successes ignored:** a success that arrives after the app went to the background must not open anything.
- **Prompt texts per action:** the reason "Show hidden slideshows" is wrong for Hide. The Face ID usage text "Face ID unlocks your hidden slideshows." needs to cover hiding too.

### 6. Names of hidden slideshows leak outside the hidden area

- **Error messages.** If a hidden folder slideshow can't be opened, the message, which contains its name, appears on the start screen (`SolaSlideshowApp.swift:262`, `StartView.swift:77`). "Update copy" from a hidden row does the same through `library.notice` (`ShowRow.swift:109`). This happens today; a visible entry makes it more common. It's the same leak Sola Tracker fixed for its toast.
- **Alerts and dialogs.** These are drawn above the black cover. The rename alert shows the name in its text field, and "Delete “name”?" shows it too. Both stay visible in the app switcher. The "…" menu adds more of these dialogs.

### 7. iCloud can undo a Hide (checked in the code)

When records merge, the newer side wins all of a slideshow's details together: name, settings, hidden, last played (`Models.swift:161-173`). Playing or renaming a slideshow updates that timestamp (`Library.swift:265-286`). So if device A hides a slideshow and device B, not yet synced, plays it, "not hidden" wins on every device. A Hide that arrives through sync also needs no authentication on the receiving device. Either `hidden` gets its own timestamp, or the brief states the limit: hidden is a display flag, and the last change wins.

### 8. The no-passcode problem is bigger than stated

- **It spreads through sync.** A slideshow hidden on a device with a passcode syncs to another device without one. There it can't be reached, and its copy downloads anyway. Only slideshows with a copy sync, so these are exactly the ones that take space.
- **The space is invisible.** The start screen counts only visible copies (`StartView.swift:166-172`). Only iOS Settings shows the app's total size.
- **The Mac is mostly safe:** authentication falls back to the login password, so this is mainly an iPhone and iPad issue.
- **A counterpoint:** turning off a passcode requires entering it. So on that device, an intruder gains nothing from opening hidden slideshows without one. One reviewer suggested a device-only "open anyway" option, or a "Delete hidden copies on this device" action worded so it never reveals whether any exist.

At minimum, the message should mention slideshows hidden earlier or on other devices, and the space they use.

### 9. The "…" menu is under-specified, and it is extra scope

- **What goes in it, and where things go:**
  - "Update copy" is in today's long-press menu. "The same items as the … menu" would drop it.
  - Hidden rows need "Unhide" instead of "Hide". Does Unhide need authentication?
  - "Delete copy" under the row isn't mentioned.
  - Nothing tells a first-time user where a hidden slideshow went.
- **It doesn't serve either motivation.** Sola Tracker hides through its long-press menu, not a "…" button. Adding "Hide" to the existing long-press menu would be the smallest fix for App Review.
- **It removes the two-tap bin**, which matches the web app on purpose (`ShowRow.swift:217-218`). Delete becomes three taps instead of two. Screenshots and Help change too.

### 10. Wording per platform

Sola Tracker's message points to "Settings > Face ID & Passcode". That is wrong on Touch ID devices ("Touch ID & Passcode") and on the Mac, which uses the login password and System Settings. "Device passcode" is also the wrong term on the Mac. The message, Help and the review notes need wording per platform, or neutral wording.

### 11. The Hidden row: placement and look

- **Placement.** The list section only appears when there are visible slideshows (`StartView.swift:86`), and the empty start screen shows an illustration instead (`StartView.swift:35-39`). So the row needs a fixed place outside both. Candidates: next to the privacy line, or a second round button next to "?" at the top right.
- **Nothing nearby may change with data,** such as the line showing how much space copies use.
- **It must look different from a slideshow** named "Hidden", and needs a fixed VoiceOver label and hint.
- **On a fresh install,** a lone "Hidden" row could read as "something of mine was hidden?".

### 12. Texts and docs

- **Help never mentions hiding,** although the review notes call it a "documented privacy feature". Help also still says "Use the pencil … and the bin" and "Choosing the same folder or album again opens its slideshow instead of adding a second one". Both become wrong.
- **The string catalog** has "Hidden slideshows" / "Versteckte Diashows", "Move “%@” to hidden", "Move to Your slideshows", and an empty state that teaches the gesture.
- **Missing glossary entries:** the English unhide label, the row label and the list title, in both languages.
- **Other places that need updates:** both READMEs, `appstore/metadata.md`, and code comments.

### 13. Smaller points

- **Double taps open twice.** Without the multi-tap logic, a double click on the Mac or a habitual double tap opens a slideshow twice. Playing from a copy isn't guarded against this (`SolaSlideshowApp.swift:237-239`): it restarts and counts as played twice. The second tap can also land in the player and skip an image.
- **A slideshow hidden elsewhere while it plays here,** on another device or in another window, becomes hidden content without an unlock. Does it close, get covered, or play until the app is next left? A row with an open rename or delete dialog can also disappear underneath that dialog.
- **Duplicates after Unhide.** Two visible slideshows can then share a folder, and a new pick opens the older one.
- **Hide every time can nag** when you hide several slideshows in a row.
- **Accessibility improves.** Hiding was a gesture only, unreachable with VoiceOver. That helps the App Review argument.
- **Code gets removed:** `MultiTap`, `onFiveTaps`, the hide confirmation, the footer and Help gestures, the pencil and bin buttons, and their strings.
- **Verification.** There are unit tests, but none for the UI. The three-result unlock mapping and a small lock-state type could get unit tests; the rest needs a manual script for iPhone, iPad and Mac, including a simulator without a passcode.

### Trade-offs that can't be avoided

- **Visible entry vs. not revealing anything.** The row reveals nothing as long as it never depends on the data. Someone watching you pass Face ID still learns you use the feature.
- **Privacy vs. a slideshow running unattended.** Locking a playing hidden slideshow when you leave protects it, but ends a picture-frame session that someone interrupted for a moment.
- **Working everywhere vs. protecting from people who know the passcode.** Device authentication can't do both. The honest answer is to say so.

**Ideal result:** hiding is an ordinary, visible feature. The start screen looks the same with zero or twenty hidden slideshows. One per-window hidden session is the only gate, reached through the Hidden row and through Hide, using one unlock helper with three results. Going to the background closes everything hidden: the list, a playing hidden slideshow and its dialogs, so no separate "locked" state is needed. Messages and dialogs about hidden slideshows never appear outside the hidden area. No new stored data, and the app ends up with less code than today.

## Goals vs. Non-Goals

* **In-Scope Goals:**
  * Remove both five-tap gestures and their code. Rows open on the first tap.
  * A "…" menu on each row with Rename, Hide and Delete, replacing the pencil and the bin. The long-press menu offers the same actions. Delete asks for confirmation.
  * Hide asks for Face ID, Touch ID or the device passcode (on the Mac, Touch ID or the login password) every time, and hides only on success. This replaces "Hide this slideshow?".
  * An always-present "Hidden" row on the start screen, also when there are no visible slideshows. No count or badge; nothing about it changes with the data.
  * Opening the hidden list asks for authentication every time, with the same prompt whether or not anything is hidden.
  * Going to the background closes the hidden list and a hidden slideshow that is playing; getting back goes through the Hidden row and its authentication. On the Mac, only minimizing or hiding counts, not switching to another app.
  * Each window has its own lock. Inside the unlocked hidden list, closing or deleting a slideshow returns to the list.
  * Messages and dialogs outside the hidden area never show a hidden slideshow's name.
  * The unlock tells "no passcode" apart from "cancelled". One shared message explains that hidden slideshows need a passcode; it appears when opening Hidden and when hiding. Cancel and failure stay silent.
  * Picking the folder or album of a hidden slideshow creates a visible duplicate, as today, in every case.
  * German terms Ausblenden / Einblenden / Ausgeblendet. Help, the App Store texts, the review notes and the READMEs describe the row and the menu.
  * iPhone, iPad and Mac in equal scope.
* **Out-of-Scope Non-Goals:**
  * Creating a hidden slideshow directly. You create a regular one and hide it.
  * Protection from someone who knows the device passcode or the Mac login password.
  * Encryption or separate storage. Hidden is a display filter; hidden slideshows stay in the same list, copies, backups exclusion and iCloud sync.
  * Hiding that the feature exists.
  * A bypass on devices without a passcode.
  * Warning that the folder or album of a picked slideshow belongs to a hidden one.
  * Detecting the Mac screen lock.
  * Fixing the iCloud race where a play or rename on an unsynced device undoes a Hide.
  * Resuming a hidden slideshow after leaving the app; it starts again from the hidden list.

## Alternatives Weighed

* **Keep the five-tap gestures.** Rejected by the author: users won't find them, they feel secretive, and they risk App Review.
* **Warn that a hidden slideshow for this folder already exists, and don't create a duplicate.** Considered by the author, then rejected. Slideshows that came through iCloud are matched by folder name only, so a different folder with the same name would be blocked, and the message would point at the wrong slideshow. Creating the duplicate, as today, doesn't hurt.
* **Keep a hidden slideshow playing on return without authentication** (today's behavior). Rejected by the author: returning needs Face ID, the same as returning to the hidden list.
* **Lock on the Mac whenever the app loses focus.** Rejected by the author: switching to another app while the slideshow runs is normal on the Mac.
* **Create hidden slideshows from the hidden screen** (as in Sola Tracker). Rejected by the author: not needed; create a regular one and hide it.
* **Hide in the "…" menu without authentication.** Rejected by the author: Hide asks every time, as in Sola Tracker.

Raised in the review and decided on 2026-11-28:

* **Add Hide to the existing long-press menu, and keep the pencil and the bin.** Rejected by the author: the "…" menu is part of this change.
* **Lock a playing hidden slideshow in place and resume after authentication.** Rejected by the author in favor of closing it: no locked state, no Cancel branch, no covering of the player's sheets.
* **Hidden list as a separate sheet.** Rejected by the author: a push on the start screen, as in Sola Tracker.
* **One authentication per foreground session.** Rejected by the author: every Hide and every open asks.
* **A device-only "open anyway" or "Delete hidden copies" option** for devices without a passcode. Rejected by the author: no bypass; the message explains.
* **Detect the Mac screen lock.** Rejected by the author: it probably needs an AppKit add-on, and macOS asks for the login password after a screen lock anyway.
* **A separate timestamp for the hidden flag** to fix the iCloud race. Rejected by the author for now: accepted as a documented limit.

## Key Decisions & Staging for Next Steps

**Decided by the author:**

* Motivation: consistency with Sola Tracker, and App Review.
* Both five-tap gestures are removed.
* A "…" menu replaces the pencil and the bin and holds Rename, Hide and Delete.
* Hide asks for Face ID, Touch ID or the passcode every time.
* The Hidden row sits on the start screen, as in Sola Tracker.
* Returning to the hidden list or to a playing hidden slideshow needs authentication.
* On the Mac, only minimizing, hiding or locking the screen counts as leaving.
* Picking the folder of a hidden slideshow always creates a visible duplicate.
* No direct creation of hidden slideshows.
* Carried over from Sola Tracker: the no-passcode message, no count on the row, the row shown when the list is empty, the German terms, corrected store texts.
* iPhone, iPad and Mac in equal scope.

**Decided on 2026-11-28 (the former open questions):**

The shared principles behind these decisions, and the English and German wording, are in `../sola-common/hidden-items.md` and `../sola-common/glossary.md`.

1. **Leaving while a hidden slideshow plays:** it closes when the app goes to the background, and so does the hidden list. You get back through the Hidden row.
2. **Mac:** only going to the background (minimizing, hiding) locks. No screen-lock detection. On the Mac the black cover also appears only in the background, not when another app takes focus; iPhone and iPad keep today's cover for the app switcher. To be checked on a real Mac.
3. **Hidden list:** a push on the start screen inside a navigation stack. Closing or deleting a hidden slideshow returns to the hidden list. Help loses all hidden-related code.
4. **Windows:** each window has its own lock. A slideshow that gets hidden while it plays in a window without an unlocked hidden list (from another window or device) closes.
5. **The menu:** visible rows offer Rename, Update copy (only with a copy), Hide, Delete; hidden rows the same with Unhide instead of Hide. Unhide needs no authentication. The long-press menu shows the same items. "Delete copy" stays as a line under the row. After Hide, the start screen says "Slideshow hidden. Find it under Hidden." without the name.
6. **iCloud race:** accepted and documented. The hidden flag is a display setting; the last change on any device wins.
7. **No passcode:** one neutral text on all platforms, without a Settings path and without mentioning storage (see the glossary). On the Mac it practically never appears.
8. **The Hidden row:** a fixed place below the list and above the privacy line, also when the list is empty. A plain small row: grey eye-slash icon, "Hidden" in grey, a chevron. VoiceOver "Hidden slideshows", hint "Asks for Face ID, Touch ID or your passcode." The privacy line stays but no longer reacts to taps.
9. **Glossary:** Hide / Unhide / Hidden / Hidden slideshows, German Ausblenden / Einblenden / Ausgeblendet / Ausgeblendete Diashows, plus the empty-list text (see the glossary).
10. **Errors about hidden slideshows:** the same messages without the name, for example "This slideshow's folder can't be opened right now."
11. **Double taps:** opening a slideshow does nothing while one is already open or starting.
12. **Verification:** unit tests for turning authentication errors into the three results; everything else in a manual checklist for iPhone, iPad and Mac, including a simulator without a passcode.

**Possible stages, each usable on its own:**

1. Groundwork with no visible change: the three-result unlock, the per-window hidden session, moving `HiddenView` and `Unlock` out of Help.
2. The Hidden row on the start screen, the no-passcode message, removing both gestures, keeping hidden names off the start screen.
3. The "…" menu with Hide behind authentication; the double-tap guard.
4. Locking on leaving, including the Mac rules.
5. Help, READMEs, string catalog, App Store texts and review notes, screenshots.
