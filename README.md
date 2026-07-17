# ScreenTranslator — New UI branch (Claude-inspired, adaptive)

Visual-redesign branch of `~/Documents/ScreenTranslator`: same features, with
a Claude-app-inspired ADAPTIVE theme — main: Claude dark (warm dark grays
#262624/#30302E, warm off-white text); light: Claude cream (#FAF9F5, white
cards); sub/accent: sky blue. An "Appearance" setting (Match system / Light /
Dark) switches app-wide, and the UI re-renders live on change (dynamic NSColors
+ effectiveAppearance observation) — see `Theme` in `App/MainWindow.swift`.
Bundle ID: com.spla6000.ScreenTranslatorSW — own Screen Recording permission
entry, but SHARES settings, vocabulary, and the API key with the classic
edition. Run only ONE edition at a time.



# ScreenTranslator

Press a hotkey → the screen you're looking at freezes → click or drag across any
word(s) → an instant translation popup appears → optionally save the pair to your
vocabulary notebook. Works on anything rendered on screen (apps, images, video)
via OCR — the windows underneath are never touched.

Swift + AppKit, ScreenCaptureKit, Vision OCR, DeepL translation.
A normal Dock app: all controls live in one main window.

## Requirements

- macOS 13 Ventura or later (macOS 14+ recommended)
- Xcode Command Line Tools: `xcode-select --install`
- A DeepL API key (free tier): https://www.deepl.com/pro-api

## Build & run

Double-click **`BuildAndRun.command`** in Finder — it stops any running copy,
rebuilds, and launches the app (log: `build/last-build.log`).
Or in Terminal: `./build.sh && open build/ScreenTranslator.app`.

> After a rebuild, macOS may drop the Screen Recording permission (the ad-hoc
> code signature changes). Re-grant it in System Settings → Privacy & Security →
> Screen Recording, then quit and relaunch the app. To stop this permanently,
> set up an Apple Development certificate in Xcode (Settings → Accounts →
> Manage Certificates) — build.sh finds and uses it automatically.

## First-time setup

1. Launch the app — the main window opens (it also shows permission status).
2. Grant **Screen Recording** permission, then quit and relaunch.
3. In the main window: set OCR source language, target language, paste your
   DeepL API key (stored in the macOS Keychain), press **Save Settings**.
4. Optional: switch **App language** (English / 日本語) — applies instantly.
5. Optional: pick a trigger from the **Presets** menu (⌘⇧T, ⌘⇧E, ⌘⇧X, ⌃⌥T,
   F6), or click **Custom…** and press any key combo (modifier or F-key
   required), a mouse side button, or a game-controller button.

## Usage

- **⌘⇧T** (or your custom trigger: key combo / mouse side button / controller
  button) — freeze the display where your mouse pointer is.
  A green bar at the bottom shows pause mode is active. Only that one display
  freezes; others stay live.
- **Click** a word / **drag** across words — translate (reading-order joining;
  no separator for Japanese/Chinese).
- **☆ Save translation** in the popup — record the pair in the vocabulary
  notebook (open it from the main window).
- **Click empty space** — dismiss the popup.
- **Esc** or the hotkey — exit the overlay you're looking at.
- **Switching Spaces / full-screen windows** — the overlay stays frozen on its
  own Space (it never appears on the others) and is still there when you swipe
  back. Pressing the hotkey on another Space opens an INDEPENDENT overlay
  there — several Spaces can each have their own frozen overlay at once.
- Closing the main window keeps the app running in the Dock; the hotkey works
  anytime. Click the Dock icon to reopen the window.

## Project structure

```
Sources/ScreenTranslator/
  App/Main.swift                   @main entry point (regular Dock app)
  App/AppDelegate.swift            main menu, window lifecycle, hotkey registration
  App/MainWindow.swift             the one window: status, actions, all settings
  App/HotkeyManager.swift          Carbon global hotkey (no Accessibility perm needed)
  App/SessionController.swift      freeze → OCR → select → translate; Space-switch auto-exit
  Capture/ScreenCaptureService.swift  single-display screenshot + Retina scaling
  OCR/OCRService.swift             Vision OCR → per-word boxes (y-axis flipped)
  OCR/WordBox.swift                internal word model
  Overlay/OverlayWindow.swift      borderless overlay on the active display
  Overlay/SelectionView.swift      hit-testing, selection, highlights, green pause bar
  Translation/TranslationProvider.swift  protocol + caching service
  Translation/DeepLProvider.swift  DeepL REST API (key from Keychain)
  Translation/TranslationPopup.swift     floating result panel + save button
  Vocabulary/VocabularyStore.swift Vocabulary.md notebook (Application Support)
  Settings/AppSettings.swift       JSON settings (~/Library/Application Support/ScreenTranslator/)
  Settings/KeychainHelper.swift    API key in Keychain
Resources/Info.plist               bundle metadata (+ AppIcon if present)
build.sh                           builds .app bundle
BuildAndRun.command                double-click: rebuild + relaunch
```

## Notes & known limitations

- The overlay appears only on the display containing the mouse pointer at
  hotkey time, and stays pinned to the Space it was created on.
- macOS 13 uses a `CGDisplayCreateImage` fallback (SCScreenshotManager needs 14+).
- No automatic source-language detection; set it in the main window.
- DRM-protected video captures as black — not solvable app-side.
- Multi-column/table layouts may join in odd order.
- Scaled ("More Space") display modes make the frozen image slightly soft —
  a side effect of macOS rendering, and a usable cue that pause mode is on.
