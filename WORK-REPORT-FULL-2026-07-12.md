# ScreenTranslator — Complete Work Report (2026-07-10 → 2026-07-12)

Consolidated record of all work. Supersedes WORK-REPORT-2026-07-10.md (kept for history).

## Phase 1 (07-10) — App created from zero

Checked the Mac (granted folder + prior-session knowledge): no existing project. Built the full app per `ScreenTranslator-macOS-Blueprint.md` at `~/Documents/ScreenTranslator/` as a Swift Package (no Xcode project; builds with Command Line Tools via `build.sh`).

Created: `Package.swift`, entry point, `AppDelegate` (then menu-bar based), `HotkeyManager` (Carbon global hotkey ⌘⇧T, no Accessibility permission needed), `SessionController` (freeze → OCR → select → translate orchestration), `ScreenCaptureService` (ScreenCaptureKit + Retina scaling; `CGDisplayCreateImage` fallback for macOS 13), `OCRService`/`WordBox` (Vision, per-word boxes, y-axis flip), `OverlayWindow`/`SelectionView` (borderless overlay, click/drag selection, reading-order + CJK joining), `TranslationProvider`/`DeepLProvider` (in-memory cache; free/paid endpoint auto-detect), `TranslationPopup`, `AppSettings` (JSON in Application Support), `KeychainHelper` (API key in Keychain only), settings UI, `Resources/Info.plist`, `build.sh`, `README.md`.

Debugging: no macOS toolchain in the sandbox, so verification = tree-sitter grammar parse of all sources (clean) + manual API review. Three issues fixed pre-build: MainActor isolation on callbacks, `acceptsMouseMovedEvents`, Vision coordinate flip.

## Phase 2 (07-10) — First build fixes

- Compile error: top-level code rejected calling a MainActor init → replaced `main.swift` with `App/Main.swift` (`@main` struct, `@MainActor static func main()`).
- OCR Sendable warnings → Vision objects created inside the background closure; `@preconcurrency import Vision`.
- `build.sh` failed on macOS's bash 3.2 (multibyte `…` after `$APP` parsed as part of the variable name) → script made pure ASCII, variables braced. The Swift compile itself had succeeded.

## Phase 3 (07-10) — API key setup

"No API key set" was not a bug: key had not been entered yet. User created a DeepL account and pasted the key into Settings (Keychain-stored; never shared in chat). App confirmed fully working.

## Phase 4 (07-10) — Feature additions (user requests)

1. **Green pause bar**: 30 pt bar at the bottom of the frozen display; "reading text…" during OCR, then usage hint. (`SelectionView`)
2. **Vocabulary notebook**: "☆ Save translation" button in the popup appends date/original/translation to a Markdown table at `~/Library/Application Support/ScreenTranslator/Vocabulary.md`; accessible in-app. New `Vocabulary/VocabularyStore.swift`; error results not savable.
3. **Blur fix attempt**: screenshot moved from CPU-resampled `NSImage.draw` to pixel-exact GPU `CALayer` contents (+ `.best` capture resolution). Residual softness traced to scaled display mode (macOS-level); user accepted it as a pause-mode cue.

User customizations (own work): app icon assets, button label "Save translation", `AppIcon.icns` plumbing in `build.sh`/Info.plist.

## Phase 5 (07-12) — Change 1: main window replaces menu bar

App became a regular Dock app; one window holds everything: hotkey reminder, Screen Recording status (+ System Settings shortcut), Capture & Translate now (hides window before freezing), Open Vocabulary Notebook, all settings incl. API key, Save (applies live), Quit. Window close keeps app + hotkey alive; Dock icon reopens. Added a minimal standard app menu (⌘Q, and ⌘V paste for the API key field).

Files: created `App/MainWindow.swift`; deleted `Settings/SettingsWindow.swift`; rewrote `AppDelegate` (no NSStatusItem; window lifecycle); `Main.swift` `.accessory` → `.regular`; removed `LSUIElement` from Info.plist. Created `BuildAndRun.command` (double-click: stop app, rebuild, relaunch, log to `build/last-build.log`).

Built & verified live on the Mac (Claude controlled Finder/Terminal, read output, inspected the window on screen). Verified: window renders fully, API key persisted, old instance stopped.

## Phase 6 (07-12) — Change 2: single-screen overlay

Problem: overlay joined all Spaces, so it followed the user when switching between full-screen windows. Fix (design agreed first):

1. Overlay now appears **only on the display containing the mouse pointer** at hotkey time; other displays stay live. OCR runs on that one image (faster).
2. **Switching Spaces auto-ends the session** (`NSWorkspace.activeSpaceDidChangeNotification` observer, registered per-session) — same as pressing Esc, so the frozen picture never follows.

Files: `ScreenCaptureService` — `captureAllDisplays()` → `capture(screen:)`; `SessionController` — target-screen resolution, single `overlayWindow` (was array), Space-change observer add/remove in begin()/end().

Verification: all sources parse cleanly; rebuilt and relaunched on the Mac via BuildAndRun.command. Live overlay test blocked by the (expected) post-rebuild Screen Recording re-grant, which only the user can perform — see below.

## Phase 7 (07-12) — Change 2 revision: overlay pinned to its Space

User feedback on Phase 6: during the swipe between Spaces the overlay briefly appeared on the incoming Space, then vanished (the auto-end). Desired: overlay stays alive on its own Space only, never visible elsewhere, until the user exits.

Root cause: `.canJoinAllSpaces` in the overlay/popup `collectionBehavior` made the windows belong to every Space. Fix:

- `OverlayWindow` & `TranslationPopup`: `collectionBehavior` → `[.stationary, .fullScreenAuxiliary]` (Space-pinned; still able to cover full-screen apps).
- `SessionController`: removed the Space-change auto-end observer entirely — the session persists until the user exits.
- Smarter hotkey: if pressed while the session lives on ANOTHER Space, the old session ends and a fresh capture starts on the current Space (uses `NSWindow.isOnActiveSpace`); on the same Space it toggles closed as before.

Rebuilt and relaunched on the Mac. README updated. As with every rebuild: Screen Recording must be re-granted by the user.

## Phase 8 (07-12) — Change 2 bug fixes: no Space yanking + multi-session

User-reported bugs: (1) after a session on Space 1 ended, activating on Space 3 put the overlay on Space 1; (2) activating on Space 3 while a session lived on Space 1 misbehaved — desired: independent overlays on several Spaces at once.

Root cause of (1) (and contributor to (2)): `NSApp.activate(ignoringOtherApps:)` at session start — macOS switches to a Space that already holds the app's windows (main window / older overlay), dragging the new overlay to the wrong Space.

Fixes:
- Session start no longer activates the app; the overlay is shown with `orderFrontRegardless()` (made key only if the app is already active). `SelectionView` gains `acceptsFirstMouse` so the first click selects a word immediately; Esc works once the overlay has been clicked (or via the hotkey anytime).
- `SessionController` rewritten for MULTIPLE simultaneous sessions (one per Space/screen): each session owns its overlay window, popup, and translation task; the translation cache is shared. Hotkey = "toggle an overlay HERE": closes the visible one on the current Space (`isOnActiveSpace` + screen match), else opens a new one — never touching sessions elsewhere. `OverlayWindow`/`SelectionView` callbacks became settable properties to support per-session wiring.
- Green bar text now says "hotkey or Esc to exit".

Rebuilt and relaunched on the Mac (build log verified: BUILD OK). Multi-Space swipe testing is only possible by the user.

## Phase 9 (07-12) — full-screen overlay fix + live debugging session

Bug: activating over a FULL-SCREEN window showed no overlay; it appeared only after leaving full screen. Claude reproduced it live (full-screen Notes), then fixed it in three steps, each verified on screen:

1. Show-then-pin (.canJoinAllSpaces at creation, pinned 300 ms later) — not sufficient: macOS evicts a pinned background window from full-screen Spaces.
2. Accessory-policy + activate — not sufficient on this macOS.
3. **Root fix: the overlay became a non-activating NSPanel** (`.nonactivatingPanel` — the Spotlight/launcher technique). Panels of background apps CAN display over other apps' full-screen Spaces and receive clicks/keys without activating the app (no Space yanking). Additionally, sessions started over a full-screen app remember that window as an "anchor" (via CGWindowList) and keep `.canJoinAllSpaces`; a Space-change observer shows the overlay only while its anchor window is on screen, hides it on other Spaces, and ends the session if the anchor disappears. Normal-Space sessions keep the pin approach. Popups follow the same rules (`pinsToSpace`).

Files: `Overlay/OverlayWindow.swift` (NSWindow → NSPanel, non-activating), `App/SessionController.swift` (anchor detection, Space observer, per-session visibility logic), `Translation/TranslationPopup.swift` (pinsToSpace flag).

Also: `build.sh` now auto-detects an Apple Development certificate for stable signing (falls back to ad-hoc — none found on this Mac, so Screen Recording re-grants after rebuilds continue until a certificate is set up; one build.sh pipefail bug fixed).

**Live test results (Claude-driven, all passed):** overlay + green bar over full-screen Notes; word click → DeepL popup + save button over full screen; no overlay on other Spaces; frozen overlay (selection intact) after leaving/returning; two simultaneous sessions (full-screen + desktop) closed independently via hotkey.

## Phase 10 (07-15) — App language (EN/JA) + custom triggers

1. **In-app localization**: new `App/L10n.swift` — every UI string is an inline
   (English, Japanese) pair; "App language / アプリの言語" setting applies live
   (window, menus, pause bar, popup, alerts rebuild instantly, no relaunch).
2. **Custom triggers**: new `App/TriggerManager.swift` routes one of three
   trigger kinds to the session toggle: any keyboard combo (Carbon; modifier or
   F-key required), mouse SIDE buttons (button 3+; NSEvent global+local
   monitors — left/right stay untouched; the click also passes to the app
   under the cursor, unavoidable without extra permissions), or any game
   controller button (GameController framework, works from the background).
   The preset hotkey list was replaced by a recorder: "Change…" → press a key
   combo / side button / controller button → Save applies it.
3. `AppSettings`: new fields (appLanguage, triggerKind, mouseButton,
   controllerButton) with tolerant decoding so existing settings.json files
   survive upgrades; trigger display-name helpers (⌘⇧T, "Mouse button 4",
   "Controller: Button A").
4. Rewritten `MainWindow.swift` (localized, rebuildable UI + recorder) and
   `AppDelegate.swift` (TriggerManager, localized menu, re-applies trigger
   after recording).

Verified live on the Mac: recorder captured ⌘⇧E → saved → overlay opened and
closed with the new keys; UI switched fully to Japanese and back, live;
settings restored to English + ⌘⇧T afterwards. Mouse side-button and
controller paths are implemented but not hardware-tested (no side-button
events can be injected remotely; no controller was connected) — user testing
welcome. Screen Recording permission survived this rebuild.

## Phase 11 (07-16) — trigger presets + Esc without clicking

1. **Presets menu**: the trigger row now has a "Presets" pull-down (⌘⇧T, ⌘⇧E,
   ⌘⇧X, ⌃⌥T, F6) next to the "Custom…" recorder — defaults are one click away,
   full customization stays. (`App/MainWindow.swift`)
2. **Esc with no click**: the overlay deliberately never takes keyboard focus
   (that's what lets it cover full-screen apps), so Esc used to need a click
   first. Now a GLOBAL Esc hotkey (Carbon) is registered ONLY while an overlay
   is visible on the active Space and unregistered the moment none is —
   re-evaluated on session start/end and on every Space switch. Esc closes the
   overlay on the screen under the mouse. Tradeoff: while a frozen overlay is
   on your current Space, Esc in other apps is captured by ScreenTranslator —
   by design, since the overlay is what you're looking at.
   (`App/SessionController.swift`; Space observer now lives for any session.)

Verified live: overlay opened over Finder from the hotkey, closed by pressing
Esc with zero clicks; presets menu applies pending trigger + save hint.

Also diagnosed (user's own experiment): a copy of the project in
~/Downloads/ScreenTranslator-main failed to build with "missing required
module 'SwiftShims'" — the copied `.build` folder caches absolute paths.
Fix inside the copied folder: `rm -rf .build && chmod +x build.sh BuildAndRun.command`,
then build normally. When sharing SOURCE, exclude `.build/` and `build/`.

## Documentation

- `README.md` renewed (Dock-app flow, single-screen overlay, Space-switch exit, vocabulary, BuildAndRun.command, current project structure, known limitations).
- This consolidated report created; `WORK-REPORT-2026-07-10.md` retained as history.

## Standing notes for the user

- **After every rebuild**: re-grant Screen Recording (System Settings → Privacy & Security), then quit & relaunch. Cause: ad-hoc signature changes per build. This goes away with a stable signing identity (e.g. Apple Developer ID — needed anyway for sharing without Gatekeeper warnings).
- Old copies `ScreenTranslator_Mac` / `ScreenTranslator_onMac` are still installed — recommend deleting to avoid hotkey conflicts.
- Each friend you share with needs their own DeepL API key; packaging (DMG + instructions) is ready to do next.
