# ScreenTranslator — Conclusive Blueprint (v2)

A complete, battle-tested specification for building a screen-freeze translation
app. Written to be handed to any AI coding agent or human developer, on any OS.
Version 1 was the pre-implementation design; this version reflects what was
actually built on macOS, every pitfall hit along the way, and how to port the
concepts elsewhere.

Status: fully implemented and verified on macOS (2026-07). Reference
implementation lives in this folder (`Sources/`).

---

## 1. Product definition

Press a global hotkey → the screen the user is looking at freezes → the user
clicks a word or drags across several words → a small popup shows the
translation → the user optionally saves the word pair to a vocabulary notebook
→ the hotkey or Esc returns to the live desktop.

Works on ANY pixels on screen (apps, images, video) because text is read by OCR
from a screenshot, never through app internals or accessibility APIs. The
windows underneath are never touched, moved, or refocused.

### Core loop
1. Global hotkey pressed.
2. Screenshot the display under the mouse pointer (that display only).
3. Show a borderless overlay covering that display, drawing the screenshot —
   visually indistinguishable from the live desktop, plus a green status bar at
   the bottom edge ("Screen paused — click or drag over text to translate ·
   hotkey or Esc to exit"). The bar is the user's cue that pause mode is on.
4. OCR the screenshot in the background → list of words with bounding boxes.
5. Click = select one word; drag = select all words intersecting the rectangle,
   joined in reading order (space-separated for Latin/Cyrillic scripts, no
   separator for Japanese/Chinese).
6. Send selection to a translation API (DeepL in v1); show popup near (not
   covering) the selection with a loading state, then the result and a
   "☆ Save translation" button that appends `date | original | translation`
   to a Markdown vocabulary document.
7. Exit: Esc, hotkey again, clicking empty space dismisses the popup only.

### Session model (important — evolved through user feedback)
- One SESSION per activation = one overlay on one display, bound to the virtual
  desktop (macOS "Space") where it was created.
- Sessions PERSIST until explicitly closed. Switching virtual desktops hides
  nothing and closes nothing: the overlay stays frozen on its own desktop, is
  NEVER visible on other desktops, and is still there when the user returns.
- MULTIPLE sessions may be alive at once (one per desktop/screen). The hotkey
  means "toggle an overlay HERE": if the current desktop shows one, close it;
  otherwise open a new one. Sessions elsewhere are untouched.
- Each session owns its popup and in-flight translation; all sessions share one
  translation cache.
- If the full-screen window a session froze ceases to exist, that session ends
  itself.

### Localization & triggers (added post-v2)
- The app UI is bilingual (English/Japanese) via an in-app language setting
  that applies live — every string is an inline (en, ja) pair (`L10n`), and the
  window/menu rebuild on change. Add languages by extending the pairs.
- The trigger is user-recordable and can be: any keyboard combo (require a
  modifier or F-key so plain typing is never hijacked), a mouse SIDE button
  (buttons 3+; never left/right; on macOS the click also passes through to the
  app under the cursor — acceptable), or any game-controller button
  (GameController framework, `shouldMonitorBackgroundEvents` for background
  delivery; address buttons by `physicalInputProfile.buttons` keys).
  One recorder UI captures whichever input arrives first.

### UI shell (evolved from v1's menu-bar design)
A single MAIN WINDOW (normal Dock/taskbar app) containing everything:
- Hotkey reminder + capture-permission status with a shortcut to system
  settings.
- Buttons: "Capture & Translate now" (hides the window first so it isn't in
  the frozen screenshot) and "Open Vocabulary Notebook".
- All settings: hotkey preset, OCR source language, target language, provider,
  API key (secure storage), popup auto-dismiss duration. Save applies
  immediately, no relaunch.
- Quit button. Closing the window keeps the app + hotkey running in the
  background; reopening is via the Dock/taskbar icon.
Rationale: users are not always comfortable with menu-bar/tray-icon UIs.

---

## 2. Architecture (platform-neutral)

```
HotkeyManager        global hotkey registration; fires toggle()
SessionController    owns Session list; toggle/begin/end; desktop tracking
  Session            overlay window + popup + translation task + anchor info
ScreenCaptureService capture ONE display (the one containing the mouse)
OCRService           screenshot -> [WordBox]; y-axis normalization
WordBox              { text, x, y, w, h (px, TOP-LEFT origin), lineIndex, wordIndex }
OverlayWindow        borderless, screen-covering, NON-ACTIVATING panel
SelectionView        draws highlights + green bar; hit-testing; click/drag; Esc
TranslationProvider  protocol; DeepLProvider impl; TranslationService adds cache
TranslationPopup     floating panel: loading state, result, save button
VocabularyStore      appends to Vocabulary.md; opens it on request
AppSettings          JSON file for non-secrets
Secure key storage   OS keychain/credential-manager for the API key ONLY
MainWindow           the all-in-one control window
```

Key invariants any implementation must keep:
- OCR coordinates are normalized to PIXELS with TOP-LEFT origin in one place
  (the OCR service); everything downstream assumes that.
- View coordinates = image pixels ÷ display scale factor. Handle per-display
  scale (Retina/HiDPI) explicitly.
- The overlay never activates/focuses the app (see §4 — hardest-won lesson).
- Word joining is script-aware (CJK: no separator).
- API keys never touch plaintext files or source code.

---

## 3. macOS reference implementation (what was actually used)

- Swift 5.9+, AppKit. SPM executable target — no Xcode project needed; a
  `build.sh` assembles the .app bundle and codesigns it. `BuildAndRun.command`
  is a double-clickable rebuild+relaunch script.
- Capture: ScreenCaptureKit `SCScreenshotManager` (macOS 14+),
  `CGDisplayCreateImage` fallback (macOS 13). Request `.best` resolution,
  width/height = display points × backingScaleFactor, cursor hidden.
- OCR: Vision `VNRecognizeTextRequest` (.accurate, languageCorrection).
  Vision returns LINES, not words: derive word boxes via
  `candidate.boundingBox(for: substringRange)` while enumerating `.byWords`.
  Vision boxes are normalized with BOTTOM-LEFT origin → flip y once.
- Hotkey: Carbon `RegisterEventHotKey` — no Accessibility permission needed
  (unlike CGEventTap).
- Overlay: **NSPanel with `[.borderless, .nonactivatingPanel]`** (see §4),
  level `.screenSaver`, `hidesOnDeactivate = false`,
  `becomesKeyOnlyIfNeeded = true`, `acceptsMouseMovedEvents = true`;
  SelectionView overrides `acceptsFirstMouse` (first click must select, not
  just focus) and `isFlipped` (top-left origin to match WordBox space).
  Screenshot rendered as GPU `CALayer.contents` at the display's
  `contentsScale` (pixel-exact; CPU `NSImage.draw` softens the image).
- Popup: NSPanel, non-activating, `NSVisualEffectView` HUD, placed below the
  selection (flips above at screen edge).
- Settings: JSON in `~/Library/Application Support/ScreenTranslator/`;
  API key in Keychain (`SecItemAdd/Update/CopyMatching`).
- Vocabulary: Markdown table in the same Application Support folder.
- Main window: programmatic AppKit (NSGridView). A regular Dock app MUST build
  a minimal main menu programmatically (SPM apps have none): without it ⌘Q
  and — critically — ⌘V paste into the API-key field do not work.
- Swift concurrency: UI classes are `@MainActor`; every callback crossing from
  non-isolated contexts (Carbon handler, timers, notification observers) hops
  via `Task { @MainActor in … }`. Entry point must be an `@main` struct with
  `@MainActor static func main()` — top-level `main.swift` code is rejected by
  current compilers when it calls MainActor initializers.

---

## 4. The Space/fullscreen problem — hardest lessons (macOS)

These consumed the most debugging time. Any macOS reimplementation should
start from these rules instead of rediscovering them:

1. **A background app's regular NSWindow is NEVER displayed over another app's
   full-screen Space**, no matter what `collectionBehavior` says. It gets
   deferred to a normal Space and appears only after the user leaves full
   screen. `.fullScreenAuxiliary` alone does not fix this.
2. **Activating the app makes the window appear — but activation of a regular
   (Dock) app switches Spaces** to wherever the app already has windows (main
   window, older overlays), teleporting the new overlay to the wrong desktop.
3. **The fix: make the overlay an NSPanel with `.nonactivatingPanel`** (the
   Spotlight/Alfred/Raycast technique). Non-activating panels of background
   apps DO display over full-screen Spaces and receive clicks and keys without
   activating the app. No activation → no Space switching → no teleporting.
4. **Binding a window to one Space:** `.canJoinAllSpaces` must be ON at
   order-front time (otherwise full-screen join fails), but if you REMOVE it
   later while the window sits on a full-screen Space, the window is evicted.
   So: sessions on a NORMAL desktop are shown with `.canJoinAllSpaces` and
   re-flagged to `[.stationary, .fullScreenAuxiliary]` ~300 ms later (pins them
   to that desktop); sessions over a FULL-SCREEN app keep `.canJoinAllSpaces`
   forever and instead remember the full-screen window they froze (the
   "anchor", found via `CGWindowListCopyWindowInfo`: frontmost layer-0 window
   covering ≥90% of the screen). An `activeSpaceDidChangeNotification` observer
   then shows the overlay only while its anchor window is on screen, hides it
   elsewhere, and ends the session if the anchor disappears. Cosmetic residue:
   during the swipe animation itself the overlay is momentarily visible on the
   incoming Space.
5. `isOnActiveSpace` is how a pinned session knows "the hotkey was pressed on
   my desktop"; anchored sessions use "is my anchor window on screen".
6. Never call `NSApp.activate` when starting a session. For Esc-without-click,
   register Esc as a GLOBAL hotkey only while an overlay is visible on the
   active Space (re-evaluate on session start/end and Space changes); the
   trigger always closes the current desktop's overlay regardless of focus.

---

## 5. Permissions, signing, distribution (macOS)

- Screen Recording permission (TCC) is mandatory; the OS prompts once. Detect
  with `CGPreflightScreenCaptureAccess()`, request with
  `CGRequestScreenCaptureAccess()`, deep-link to
  `x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture`.
  The grant takes effect only after app relaunch. Show the status in the UI.
- **TCC is keyed to the code signature.** Ad-hoc signing (`codesign -s -`)
  changes identity every build → permission resets on EVERY rebuild. Use a
  stable identity (free "Apple Development" certificate from Xcode is enough
  for local work; `build.sh` auto-detects one). For distribution to others:
  Developer ID + notarization ($99/yr) or recipients must right-click → Open
  past Gatekeeper.
- Carbon hotkeys need NO permission. Avoid CGEventTap (needs Accessibility).
- Each user needs their own translation API key (DeepL free tier: 500k
  chars/month; free keys end `:fx` → `api-free.deepl.com`, paid →
  `api.deepl.com`; `Authorization: DeepL-Auth-Key <key>`).

---

## 6. Porting map (Windows / Linux)

| Concern | macOS (built) | Windows | Linux (X11 / Wayland) |
|---|---|---|---|
| Global hotkey | Carbon RegisterEventHotKey | RegisterHotKey (user32) | XGrabKey / compositor shortcuts portal |
| Single-display capture | ScreenCaptureKit | Windows.Graphics.Capture or DXGI duplication | XShm/XGetImage / ScreenCast portal (PipeWire) |
| OCR | Vision (lines→derive words) | Windows.Media.Ocr (already word-level: OcrWord) | Tesseract (word-level TSV) |
| Overlay window | Non-activating NSPanel, level screenSaver | WS_EX_NOACTIVATE \| WS_EX_TOPMOST \| WS_EX_TOOLWINDOW popup | override-redirect topmost window / layer-shell (wlr) |
| "Stay on one virtual desktop" | §4 dance | IVirtualDesktopManager (pin/query per-window) | per-desktop by default (X11); Wayland varies |
| Fullscreen-app coverage | non-activating panel required | topmost windows cover fullscreen apps (except exclusive-fullscreen games) | compositor-dependent |
| Secure key storage | Keychain | Credential Manager (CredWrite) | libsecret / KWallet |
| Settings dir | ~/Library/Application Support/ | %APPDATA% | ~/.config/ |
| Permission | Screen Recording TCC | none for capture | Wayland: ScreenCast portal consent |
| DRM content | black frame (unsolvable) | black frame (unsolvable) | same |

Notes for porters:
- The macOS Space juggling (§4) is macOS-specific. Windows/X11 ports are far
  simpler: a no-activate topmost window naturally stays on its virtual desktop.
- Windows OCR returns words directly — skip the line-splitting logic.
- Keep the WordBox model, session model, and script-aware joining identical.

## 7. Build-order recommendation (for an AI agent)

1. Hotkey toggles an empty screen-covering non-activating overlay (verify: no
   focus stolen, appears over a full-screen app — test this FIRST, it dictates
   the window type).
2. Screenshot as pixel-exact overlay background (verify indistinguishable).
3. OCR → WordBox list; log and spot-check coordinates incl. y-flip and scale.
4. Hit-zones + click selection (+ hover highlight; enable mouse-moved events).
5. Drag selection + reading-order/script-aware joining.
6. Translation API + popup (loading → result/error; cache; key from secure
   storage at call time).
7. Green pause bar, vocabulary save button + notebook.
8. Main window with all settings; hotkey re-registration on save.
9. Session persistence & multi-desktop rules (§1 session model, §4 on macOS).
10. Permission flows, stable signing, packaging.

Verification checklist (what "done" looked like, all user-confirmed):
- Overlay over a normal desktop, over a full-screen app, on the mouse's display.
- Word click → correct translation popup; drag → joined phrase; empty click →
  popup dismissed; save button appends to notebook.
- Switch virtual desktop: overlay absent elsewhere, intact (selection included)
  on return; independent second session on another desktop; hotkey closes only
  the current desktop's session; Esc works after clicking the overlay.
- Rebuild → permission behavior understood/stable.

## 8. Known limitations (accepted for v1)

- Scaled ("More Space") display modes soften the frozen image slightly
  (macOS framebuffer scaling; doubles as a pause cue).
- Overlay flashes on the incoming Space during the swipe animation for
  full-screen-anchored sessions (macOS).
- No auto language detection; multi-column reading order imperfect; DRM video
  captures black; low-confidence OCR on stylized text.
- While an overlay is visible on the active virtual desktop, Esc is captured
  globally (registered/unregistered dynamically) to close it without a click;
  other apps get Esc back the moment no overlay is visible there.
