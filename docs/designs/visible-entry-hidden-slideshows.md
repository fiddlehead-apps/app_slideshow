# Visible Entry to Hidden Slideshows

*   **Author:** Christoph Schneider
*   **Status:** Approved
*   **Date:** 2026-11-28

--------------------------------------------------------------------------------

## Overview

Sola Slideshow lets you hide slideshows that are more private than others, for example of personal photos. Hidden slideshows don't appear in "Your slideshows" on the start screen. Today both hiding a slideshow and seeing hidden ones work only through secret gestures. This design replaces them with ordinary, visible controls:

*   a "…" menu on each slideshow with Rename, Hide and Delete;
*   a small "Hidden" row on the start screen that is always there.

Both ask for Face ID, Touch ID or the device passcode every time; on the Mac, Touch ID or the login password. This follows the same principles as hidden trackers in Sola Tracker, written down for all Sola apps in [`../sola-common/hidden-items.md`](../../../sola-common/hidden-items.md). The words used are in [`../sola-common/glossary.md`](../../../sola-common/glossary.md).

The change is in the app's views:

*   the start screen (`SolaSlideshow/StartView.swift`) and its rows (`SolaSlideshow/ShowRow.swift`);
*   how the window puts the screens together (`SolaSlideshow/SolaSlideshowApp.swift`);
*   Help and the hidden list, which move out of `SolaSlideshow/HelpView.swift`.

It also updates the texts in the string catalog, the App Store review notes and the READMEs. The data model does not change: a slideshow is hidden when `Show.hidden` is true, as today.

## The Problem

To hide a slideshow today, you tap it five times quickly and confirm "Hide this slideshow?" (`ShowRow.swift:MultiTap`, `StartView.swift:hideCandidate`). To see hidden slideshows, you tap the privacy line under the list, or the "Private" paragraph in Help, five times. Then you confirm with Face ID, Touch ID or the passcode, and the hidden list opens as a page inside the Help sheet (`StartView.swift`, `HelpView.swift:HiddenView`). This causes three problems:

1.  **People don't find it.** Nothing on screen hints at either gesture, and Help doesn't mention hiding at all. Someone who hides a slideshow and forgets the gesture has no visible way back. VoiceOver users can't hide a slideshow at all.
2.  **It is inconsistent with Sola Tracker.** Sola Tracker is replacing the same kind of gesture with a visible "Hidden" row (`../app_tracker/design_draft.md`). The Sola apps should handle private items the same way.
3. **It risks App Review.** App Review has guidelines against hidden or undocumented features. Today the review notes have to describe the tap sequences (`appstore/metadata.md:131, 135`) so the reviewer can find them.

The gesture also costs every user something: since the app has to tell one tap from five, a normal tap on a slideshow waits 300 ms before it opens.

Three weaknesses of today's design become more visible once the feature is easy to find:

*   **On a device without a passcode, a slideshow can be hidden but never shown again.** Hiding works without any check. Opening hidden slideshows fails silently, because `Unlock.run()` returns the same `false` for "no passcode", "cancelled" and "failed" (`HelpView.swift:Unlock`). The slideshow and its copy stay on the device, and nobody can see, unhide or delete them.
*   **A playing hidden slideshow keeps playing after you leave the app.** Going to the background only closes the Help sheet (`SolaSlideshowApp.swift:onChange(of: scenePhase)`). When you come back, the hidden slideshow is still on screen, without authentication.
*   **Names of hidden slideshows can show up on the start screen.** If a hidden folder slideshow can't be opened, or "Update copy" fails, the error message with the slideshow's name appears on the start screen (`SolaSlideshowApp.swift:openSource`, `ShowRow.swift`, `Library.explain`).

**Proposed solution in one sentence:** replace both gestures with a "…" menu on each slideshow (Hide behind authentication) and an always-present "Hidden" row on the start screen (opening behind authentication). Going to the background closes everything hidden.

## Goals

*   **No secret gestures.** Both five-tap gestures and their code are removed. A tap on a slideshow opens it immediately. Hiding and unhiding work with VoiceOver.
*   **A "…" menu on every row.** It replaces the pencil and the bin. Visible slideshows offer Rename, Update copy (only for a folder or album slideshow with a finished copy, as today), Hide and Delete. Hidden slideshows offer the same, with Unhide instead of Hide. Delete asks for confirmation. The long-press menu offers the same actions. "Delete copy" stays as a line under the row.
*   **Hiding needs authentication.** Hide asks for Face ID, Touch ID or the passcode every time. The slideshow is hidden only after that succeeds. This replaces "Hide this slideshow?". Afterwards the start screen says "Slideshow hidden. Find it under Hidden." without the name. Unhide in the unlocked hidden list needs no extra prompt.
*   **One visible way in.** A "Hidden" row is always shown at the same place on the start screen: below the list, above the privacy line, also when there are no visible slideshows.
    *   It looks like a plain settings cell, not like a slideshow.
    *   Its look and text never change with the data: no count, no badge.
    *   VoiceOver reads "Hidden slideshows" with the hint "Asks for Face ID, Touch ID or your passcode."
*   **Authentication on every open.** Each tap on the row asks for authentication, with the same prompt whether or not anything is hidden. Only one prompt runs at a time. A success that arrives after the app went to the background is ignored.
*   **A clear message without a passcode.** When the device has no passcode, opening Hidden and choosing Hide show the same message: hidden slideshows need a passcode, and slideshows hidden earlier, or on other devices, show up again once one is set. Cancelling or failing authentication shows nothing.
*   **You stay in the hidden area.** The hidden list opens on the start screen, not in Help. Playing, closing, renaming, deleting and unhiding a hidden slideshow return to the hidden list.
*   **Leaving the app closes everything hidden.** When the app goes to the background, the hidden list closes, a hidden slideshow that is playing closes, and dialogs about hidden slideshows close. Getting back goes through the Hidden row.
    *   On iPhone and iPad, the black cover keeps hidden content out of the app switcher, as today.
    *   On the Mac, only hiding the app (Cmd-H) or minimizing a window counts as leaving. Switching to another app, or to another desktop while the slideshow runs full screen, neither closes it nor stops it. Minimizing any window closes hidden content in all of the app's windows.
*   **Each window has its own lock.** On iPad and Mac, unlocking the hidden list in one window doesn't unlock another. A slideshow that gets hidden while it plays in a window without an unlocked hidden list closes, whether it was hidden in another window or on another device.
*   **Hidden names stay in the hidden area.** No message or dialog outside the hidden list shows a hidden slideshow's name. Error messages about a hidden slideshow leave the name out.
*   **No double opens.** Without the tap counting, a quick second tap or a double click on the Mac must not open the slideshow twice.
*   **Accurate texts.** These describe the row and the menu, and say that Face ID, Touch ID or the passcode opens Hidden:
    *   Help, which gets a section about hiding;
    *   the App Store description and review notes;
    *   the READMEs;
    *   the English and German strings, using the glossary (Ausblenden / Einblenden / Ausgeblendet).

## Non-Goals

*   **Creating a hidden slideshow directly.** You create a regular slideshow and hide it. It is visible for that moment, and other synced devices may list it before the hidden flag arrives.
*   **Protection from someone who knows the passcode** or the Mac login password. Knowing it opens Hidden, as does an alternate Face ID appearance enrolled on the device. This is accepted.
*   **Encryption or separate storage.** Hidden is a display setting. Hidden slideshows stay in the same list, the same copies folder and the same iCloud sync as all others.
*   **Hiding that the feature exists.** The row is always visible on purpose.
*   **Resuming a hidden slideshow after leaving the app.** It closes and starts again from the hidden list.
*   **Detecting the Mac screen lock.** macOS asks for the login password after a screen lock anyway.
*   **Fixing the iCloud race** in which playing or renaming a slideshow on a device that hasn't synced yet undoes a Hide made on another device. The hidden flag is a display setting, and the last change on any device wins. This is documented as a limit.
*   **A bypass on devices without a passcode.** Slideshows hidden earlier, or on another device, stay unreachable there until a passcode is set. They are not deleted.
*   **Warning that a picked folder or album belongs to a hidden slideshow.** Picking it creates a visible second slideshow, as today.
*   **Showing the storage used by hidden copies** on the start screen.

## Open Questions

*   ~~**How Mac Catalyst reports the window state.**~~ Settled by TestFlight testing (2026-11-30): a full-screen window on another desktop goes to the background too, so "background" can't tell it from minimizing. The Mac now listens for AppKit's `NSApplicationDidHideNotification` and `NSWindowDidMiniaturizeNotification` instead. The original assumption was: the Mac rules assume that minimizing or hiding the window puts the scene in the background, and that clicking into another app leaves it active or only inactive. The implementation is built on this assumption and is checked on a real Mac afterwards (see the Verification Plan). If minimizing doesn't reach the background, the Mac needs a different signal.

## Critical User Journeys (CUJs)

### CUJ 1: Hide a slideshow

*   **Given**: The device has a passcode. "Holiday" is in Your slideshows.
*   **When**: You tap "…" on "Holiday", choose Hide, and pass Face ID.
*   **Then**: "Holiday" disappears from the list. The start screen says "Slideshow hidden. Find it under Hidden." If you cancel Face ID instead, nothing happens and nothing is shown.

### CUJ 2: Play a hidden slideshow

*   **Given**: "Holiday" is hidden.
*   **When**: You tap the Hidden row, pass Face ID, and tap "Holiday" in the hidden list.
*   **Then**: It plays right away. When you close it, you are back in the hidden list. Swiping back or tapping the back button returns to the start screen, and the next visit asks for Face ID again.

### CUJ 3: Leave the app while a hidden slideshow plays

*   **Given**: "Holiday" plays from the hidden list on an iPhone.
*   **When**: You swipe up to the Home Screen and come back.
*   **Then**: The app switcher showed black. On return you see the start screen; the slideshow and the hidden list are closed.

### CUJ 4: Mac, switching apps

*   **Given**: "Holiday" plays from the hidden list in a window on the Mac.
*   **When**: You click into another app, then back. You switch to another desktop while the slideshow runs full screen, then back. Later you minimize the window and restore it.
*   **Then**: Clicking into another app or switching desktops changes nothing: the slideshow keeps playing. After minimizing, the restored window shows the start screen.

### CUJ 5: No passcode

*   **Given**: The iPhone has no passcode.
*   **When**: You tap the Hidden row, or choose Hide on a slideshow.
*   **Then**: The alert "Hidden slideshows need a passcode" appears with an OK button. Nothing is hidden and nothing opens.

### CUJ 6: Unhide

*   **Given**: The hidden list is open and shows "Holiday".
*   **When**: You tap "…" on "Holiday" and choose Unhide.
*   **Then**: It leaves the hidden list at once and is back in Your slideshows. No extra authentication.

## Technical Plan (Architecture)

### Where the screens live

Today the start screen sits directly in the window's `ZStack`, and the hidden list is a page inside the Help sheet. The new structure:

```text
RootView (one per window)
 └─ ZStack
     ├─ NavigationStack ── StartView (navigation bar hidden; "?" overlay as today)
     │                      ├─ list rows with "…" menu
     │                      ├─ Hidden row ──(authenticated push)──► HiddenView
     │                      └─ privacy line (plain text)
     ├─ PlayerView        (above the stack, as today)
     └─ black cover       (above everything while hidden content may be seen in the app switcher)
 sheets: HelpView (no hidden code any more), AlbumPicker
 alerts: "Hidden slideshows need a passcode"
```

Because the player sits above the navigation stack, closing a slideshow that was started from the hidden list shows the hidden list again. Because the hidden list is no longer a sheet, the existing window cover also covers it, so `HelpView` loses its own cover.

### The hidden session

`RootView` holds the window's hidden session in one value, `hiddenOpen`: true while `HiddenView` is pushed. It is the only "unlocked" state:

*   It becomes true only after a successful unlock started from the Hidden row.
*   It becomes false when the user goes back, and when the scene goes to the background.
*   `showsHiddenContent` is `hiddenOpen`, or the player shows a slideshow whose `hidden` flag is true (read live from the library).
*   A playing slideshow that is hidden while `hiddenOpen` is false is closed. `RootView` watches the value "player is open, its slideshow is hidden, and `hiddenOpen` is false" and closes the player when it turns true. This covers a Hide from another window, a Hide that arrives through iCloud, and the background case.

Each window has its own `RootView`, so each window has its own session. Nothing about the session is stored.

### Unlocking

`Unlock.run(reason:)` returns one of three outcomes:

| Outcome | When | What the app does |
| --- | --- | --- |
| `unlocked` | `evaluatePolicy(.deviceOwnerAuthentication)` succeeds | Opens Hidden or hides the slideshow |
| `unavailable` | `canEvaluatePolicy` fails, or the error is `LAError.passcodeNotSet` | Shows the no-passcode alert |
| `cancelled` | Any other error (cancel, failure, system cancel) | Nothing |

A pure function `Unlock.outcome(for:)` turns an error into an outcome, so it can be unit-tested. The reason text is "Show hidden slideshows" for opening and "Hide a slideshow" for hiding.

`RootView` guards every unlock:

*   **One at a time:** a flag `unlocking` ignores a second request while a prompt is open.
*   **Late successes:** a counter `lockGeneration` goes up when the scene goes to the background. A success whose generation is no longer current is dropped.

The Face ID prompt makes the scene inactive, not background, so neither the lock nor the cover reacts to its own prompt.

### Leaving the app

On iPhone and iPad on `scenePhase == .background`, and on the Mac on AppKit's `NSApplicationDidHideNotification` (Cmd-H) or `NSWindowDidMiniaturizeNotification` (any window minimized), `RootView.lockHidden()`:

1.  increases `lockGeneration`;
2.  closes the player if it shows a hidden slideshow;
3.  sets `hiddenOpen` to false, which pops `HiddenView` together with any rename alert or delete dialog shown by its rows.

The cover condition differs by platform:

*   **iPhone and iPad:** `scenePhase != .active && showsHiddenContent`, as today, so the app-switcher snapshot is black.
*   **Mac:** `scenePhase == .background && showsHiddenContent`. Losing focus never covers. A full-screen window on another desktop is in the background, so it is covered there (for example in Mission Control) but keeps playing, and shows again when you switch back.

### The row and its menu

`ShowRow` loses the tap counting, the pencil, the eye button and the two-tap bin. It gets one "…" button (`Menu`) whose items are built in one place and also used for the long-press menu:

*   Rename;
*   Update copy, for a folder or album slideshow with a finished copy (unchanged condition);
*   Hide on visible rows, Unhide on hidden rows;
*   Delete (destructive), which opens the existing confirmation.

Hide calls back to `RootView` (`onHide`), which unlocks and then calls `library.setHidden(id, true)` and shows the message "Slideshow hidden. Find it under Hidden.". Unhide calls `library.setHidden(id, false)` directly. A tap on the row opens the slideshow at once. `RootView.openSaved` ignores a call while the player is open or a source is being read, so a double tap or double click opens it only once.

### Messages in the hidden area

`Library.explain(_:for:)` leaves out the name when the slideshow is hidden ("The folder of this slideshow can't be opened right now…"). This covers both places that show these errors: opening a slideshow from its source, and Update copy. `HiddenView` shows the same message line and wait card as the start screen, so a hidden slideshow that is being read from its folder, or fails to open, is visible where the user is. The wait card becomes a small shared view.

### Help and texts

`HelpView` loses `Unlock`, `HiddenView`, `startHidden`, `covered`, `unlocked` and its cover. Its "Private" paragraph becomes plain text. It gets a section "Hidden slideshows" describing the "…" menu, the Hidden row and authentication. The "Your slideshows" section describes the "…" menu instead of the pencil and bin, and says that picking the folder of a hidden slideshow adds a new one.

All new and changed texts follow `../sola-common/glossary.md`. German strings that say "versteckt" change to "ausgeblendet".

## Alternatives Considered

### Alternative A: Keep the five-tap gestures

*   **Pros**: No work. Nothing on screen shows the feature exists.
*   **Cons**: Nobody finds it, VoiceOver can't use it, every tap waits 300 ms, and App Review may object.
*   **Reason for Rejection**: Rejected by author: users won't find the gestures, they feel secretive, and they risk App Review.

### Alternative B: Add Hide to the existing long-press menu, keep the pencil and the bin

*   **Pros**: The smallest change that makes hiding visible. Delete stays two taps, as in the web app.
*   **Cons**: Long-press menus are themselves hard to discover. The row keeps two icon buttons.
*   **Reason for Rejection**: Rejected by author: a visible "…" menu holds Rename, Hide and Delete.

### Alternative C: Lock a playing hidden slideshow in place and resume after authentication

*   **Pros**: An interrupted slideshow can continue where it was.
*   **Cons**: Needs a locked-but-visible state, a decision about pausing and the screen staying on behind the cover, a Cancel branch, and a way to cover the player's settings sheet. Prompting on return risks reacting to its own Face ID prompt.
*   **Reason for Rejection**: Rejected by author: closing the slideshow on leaving is simpler and leaves no locked state.

### Alternative D: The hidden list as a separate sheet

*   **Pros**: Fewer changes to the start screen.
*   **Cons**: A sheet has to cover itself, and closing a hidden slideshow would land on the start screen.
*   **Reason for Rejection**: Rejected by author: a push on the start screen, as in Sola Tracker.

### Alternative E: Warn that a hidden slideshow for this folder exists, and don't create a duplicate

*   **Pros**: No second slideshow and no second copy.
*   **Cons**: iCloud-synced slideshows are matched by folder name only, so another folder with the same name would be blocked, and the message would point at the wrong slideshow.
*   **Reason for Rejection**: Rejected by author: creating the visible duplicate, as today, does no harm.

### Alternative F: One authentication per foreground session

*   **Pros**: Hiding several slideshows asks only once.
*   **Cons**: A second state to track, and a different rule from Sola Tracker.
*   **Reason for Rejection**: Rejected by author: every Hide and every open asks.

### Alternative G: Lock on the Mac whenever the app loses focus, and detect the screen lock

*   **Pros**: Stricter on a shared Mac.
*   **Cons**: Switching apps while a slideshow runs on a second screen is normal on the Mac. The screen lock probably can't be detected from Mac Catalyst without an AppKit add-on, and macOS asks for the login password after it anyway.
*   **Reason for Rejection**: Rejected by author: only minimizing or hiding counts as leaving.

### Alternative H: A separate timestamp for the hidden flag

*   **Pros**: A play or rename on a device that hasn't synced yet couldn't undo a Hide.
*   **Cons**: A new field in the model and the iCloud record, with migration.
*   **Reason for Rejection**: Rejected by author for now: accepted as a documented limit.

### Alternative I: A bypass or a "Delete hidden copies" action on devices without a passcode

*   **Pros**: Storage used by unreachable hidden slideshows could be freed.
*   **Cons**: A bypass weakens the lock; a delete action has to be worded so it never reveals whether anything is hidden.
*   **Reason for Rejection**: Rejected by author: no bypass; the message explains how to get the slideshows back.

### Alternative J: Create hidden slideshows directly from the hidden list

*   **Pros**: A new hidden slideshow is never visible, not even for a moment.
*   **Cons**: The picking flow lives on the start screen and would need a second entry point.
*   **Reason for Rejection**: Rejected by author: create a regular slideshow and hide it.

--------------------------------------------------------------------------------

## Non-Functional Requirements

*   **Privacy:** hidden names never appear outside the hidden list. The app switcher never shows hidden content on iPhone and iPad. Authentication uses LocalAuthentication only; nothing about it is stored.
*   **Compatibility:** no change to `Show`, `library.json` or the iCloud records. Older versions read the same data. The Face ID usage text changes; this needs no migration.
*   **Rollback:** reverting the change brings the gestures back with the same data.

--------------------------------------------------------------------------------

### Additional Resources

*   [`../sola-common/hidden-items.md`](../../../sola-common/hidden-items.md) – principles shared by the Sola apps.
*   [`../sola-common/glossary.md`](../../../sola-common/glossary.md) – English and German terms and fixed texts.
*   [`../app_tracker/design_draft.md`](../../../app_tracker/design_draft.md) – the same change in Sola Tracker.
*   `concepts_brief.md` – brainstorm and review findings.

### Future Improvements

*   **A separate timestamp for the hidden flag**, so iCloud can't undo a Hide.
*   **Mac screen-lock detection**, if a Catalyst-friendly signal turns up.
*   **Fresh App Store screenshots** that show the "…" menu and the Hidden row.

--------------------------------------------------------------------------------

## Detailed Implementation Plan

### Target Files to Create/Modify

#### 1. `SolaSlideshow/Hidden.swift` (Create)

*   **Type / Scope**: SwiftUI views and helpers (new file; the project uses synchronized folders, so it needs no project-file change).
*   **Proposed Changes**:
    *   `enum Unlock` moves here from `HelpView.swift`, with `enum Outcome { case unlocked, cancelled, unavailable }`, `static func run(reason: String) async -> Outcome`, and `static func outcome(for error: Error) -> Outcome` (`LAError.passcodeNotSet` → `unavailable`, everything else → `cancelled`). A failing `canEvaluatePolicy` returns `unavailable`.
    *   `HiddenView` moves here from `HelpView.swift`. It shows the message line and the wait card (bindings from `RootView`), the rows with `inHidden: true`, the copy usage line, and the empty state "No hidden slideshows. To hide one, choose Hide in its … menu.". It sets the title "Hidden slideshows" and shows the navigation bar.
    *   `HiddenRow`: the start screen's entry. A plain button: grey `eye.slash` icon, "Hidden" in `Color.muted`, a chevron, about 44 pt high. Accessibility label "Hidden slideshows", hint "Asks for Face ID, Touch ID or your passcode.".

#### 2. `SolaSlideshow/SolaSlideshowApp.swift` (Modify)

*   **Type / Scope**: Window composition (`RootView`).
*   **Proposed Changes**:
    *   Wrap `StartView` in a `NavigationStack` with `.navigationDestination(isPresented: $hiddenOpen) { HiddenView(…) }`.
    *   New state: `hiddenOpen`, `unlocking`, `lockGeneration`, `askPasscode`. Remove `helpStartsHidden`.
    *   `openHidden()`: guard `!unlocking`, run `Unlock.run(reason: "Show hidden slideshows")`, check the generation, then set `hiddenOpen = true`, or show the passcode alert on `unavailable`.
    *   `hide(_ show:)`: the same pattern with "Hide a slideshow"; on success `library.setHidden(id, true)` with animation and `message = "Slideshow hidden. Find it under Hidden."`.
    *   `.alert("Hidden slideshows need a passcode", isPresented: $askPasscode)` with the message from the glossary and an OK button.
    *   `onChange(of: scenePhase)`: on `.background`, increase `lockGeneration`, close the player if it shows a hidden slideshow, set `hiddenOpen = false`. Keep `syncNow()` on `.active`.
    *   A computed `playsHiddenWhileLocked` (player open, slideshow hidden, `hiddenOpen` false) with `onChange` that closes the player.
    *   The cover condition per platform (`#if targetEnvironment(macCatalyst)`).
    *   `showsHiddenContent` uses `hiddenOpen` instead of `showHelp`.
    *   `openSaved`: return early while `player.isOpen` or `waiting != nil`.
    *   `HelpView(library:onOpen:)` no longer gets `startHidden` or `covered`, and no longer opens slideshows: its `onOpen` is removed.

#### 3. `SolaSlideshow/StartView.swift` (Modify)

*   **Type / Scope**: Start screen.
*   **Proposed Changes**:
    *   Add `HiddenRow` after the list section and before the privacy line, always shown (also when the list is empty).
    *   Add `onHide: (Show) -> Void`; pass it to every `ShowRow`.
    *   Remove `hideCandidate`, its confirmation dialog, and the multi-tap on the privacy line.
    *   Move the wait card into a shared `WaitCard` view, used here and in `HiddenView`.
    *   Hide the navigation bar on the start screen.

#### 4. `SolaSlideshow/ShowRow.swift` (Modify)

*   **Type / Scope**: List row.
*   **Proposed Changes**:
    *   Delete `MultiTap` and `onMultiTap`.
    *   Replace `onFiveTaps` with `onHide: ((Show) -> Void)?`.
    *   Replace the pencil, eye and bin buttons with one `Menu` ("ellipsis", 44 × 44 pt, accessibility label "More actions for <name>"). Its items come from one `@ViewBuilder menuItems`, which `.contextMenu` uses too: Rename, Update copy (same condition as today), Hide or Unhide (eye.slash / eye), Delete (destructive; sets `askDelete`).
    *   The main area opens on a plain tap for every row.
    *   Delete `deleteButton`, `iconButton`, `confirmDelete` and `confirmTask`.

#### 5. `SolaSlideshow/HelpView.swift` (Modify)

*   **Type / Scope**: Help sheet.
*   **Proposed Changes**:
    *   Remove `Unlock`, `HiddenView`, `startHidden`, `covered`, `unlocked`, `onOpen`, the navigation destination, the cover overlay, and the multi-tap on "Private".
    *   Add a section "Hidden slideshows": "To keep a slideshow out of your list, tap … and choose Hide. Hidden slideshows are under Hidden at the bottom of the start screen. Hiding and opening them asks for Face ID, Touch ID or your passcode every time, and leaving the app closes them. Someone who knows your passcode can open them too."
    *   Change "Your slideshows" to describe the "…" menu, and to say that choosing the folder or album of a hidden slideshow adds a new slideshow.

#### 6. `SolaSlideshow/Library.swift` (Modify)

*   **Type / Scope**: List model.
*   **Proposed Changes**: `explain(_:for:)` returns name-free texts when `s.hidden` is true: "The album of this slideshow can't be found in Photos anymore. Choose the album again." and "The folder of this slideshow can't be opened right now. If it was moved or deleted, choose the folder again.".

#### 7. `SolaSlideshow/Localizable.xcstrings` (Modify)

*   **Type / Scope**: String catalog.
*   **Proposed Changes**: Add German translations for every new string (taken from the glossary where it has them). Remove the strings that disappear (the hide confirmation, "Move to Your slideshows", the gesture empty state, the pencil and bin labels, the old Help text). Change remaining German "versteckt…" values to "ausgeblendet…".

#### 8. `SolaSlideshow/InfoPlist.xcstrings` and `SolaSlideshow.xcodeproj/project.pbxproj` (Modify)

*   **Type / Scope**: Face ID usage text.
*   **Proposed Changes**: "Face ID unlocks your hidden slideshows." becomes "Face ID protects your hidden slideshows." (German "Face ID schützt deine ausgeblendeten Diashows.") in both build configurations and the catalog.

#### 9. `SolaSlideshowTests/UnlockTests.swift` (Create)

*   **Type / Scope**: Unit tests (Swift Testing).
*   **Proposed Changes**: `Unlock.outcome(for:)` maps `LAError.passcodeNotSet` to `unavailable`, and `userCancel`, `systemCancel`, `appCancel`, `authenticationFailed` and a non-LocalAuthentication error to `cancelled`.

#### 10. `appstore/metadata.md` (Modify)

*   **Type / Scope**: App Store texts.
*   **Proposed Changes**: German "verstecken" becomes "ausblenden" in the feature list. The review notes, in German and English, describe the "…" menu, the Hidden row below the list, authentication every time (also when nothing is hidden), the no-passcode alert, and that leaving the app closes hidden slideshows.

#### 11. `README.md` and `SolaSlideshow/README.md` (Modify)

*   **Type / Scope**: Contracts.
*   **Proposed Changes**: Rewrite the hidden-slideshow invariants: no gestures, the "…" menu, the Hidden row, three-outcome unlock, per-window session, closing on background, the cover rule per platform, name-free messages, the double-open guard, and the iCloud race as a documented limit. Update the interface entries for `ShowRow`, `HelpView`, `Unlock`, `HiddenView` and `HiddenRow`, and the file table.

#### 12. `../sola-common/hidden-items.md` (Modify, only if the implementation changes a principle)

*   **Type / Scope**: Shared principles.
*   **Proposed Changes**: None expected. If the Mac check changes the leaving rule, record it here too.

### Verification Plan

*   **Compilation/Build**: `./build.sh --sim` and `./build.sh --mac-check`.
*   **Unit Tests**: `./build.sh --test`, including the new `UnlockTests`.
*   **Manual checks** (simulator, iPhone and Mac):
    1.  A tap on a slideshow opens it without delay; a double tap opens it once.
    2.  "…" shows Rename, Update copy (when it applies), Hide, Delete; long-press shows the same.
    3.  Hide with Face ID succeeds; cancelling Face ID does nothing.
    4.  The Hidden row is there with zero and with several hidden slideshows, and with an empty list; it never shows a count.
    5.  A simulator without enrolled Face ID and without a passcode shows the passcode alert for the row and for Hide.
    6.  Playing from the hidden list and closing returns to the hidden list; Unhide moves the slideshow back.
    7.  iPhone: going to the Home Screen while the hidden list or a hidden slideshow is open shows black in the app switcher and the start screen on return.
    8.  Mac: clicking into another app, and switching desktops away from a full-screen slideshow and back, keep a hidden slideshow playing; minimizing and Cmd-H close it.
    9.  A hidden folder slideshow whose folder is gone shows a message without its name.
    10. No German screen says "versteckt".

--------------------------------------------------------------------------------

*Drafted with EGM*
