import AppKit
import CoreGraphics

/// Manages "freeze → OCR → select → translate" sessions.
///
/// MULTIPLE sessions can be alive at once — one per Space/screen. Each session
/// owns its overlay window, popup, and translation task; they share one
/// translation cache. The hotkey means "toggle an overlay HERE".
///
/// Space behavior (hard-won rules of macOS window management):
/// - The app is NOT activated when a session starts: activating a Dock app
///   makes macOS switch to a Space that already has our windows, teleporting
///   the new overlay to the wrong Space.
/// - A background app's window only appears over a FULL-SCREEN app if it has
///   .canJoinAllSpaces at the moment it's shown — and it gets evicted from the
///   full-screen Space if that flag is later removed. So:
///   * Sessions on a NORMAL Space: shown with .canJoinAllSpaces, then pinned
///     to their Space moments later (pinToCurrentSpace).
///   * Sessions over a FULL-SCREEN app: keep .canJoinAllSpaces permanently and
///     remember the full-screen window they froze (the "anchor"). A Space-
///     change observer shows the overlay only while that anchor window is on
///     screen, hides it elsewhere, and ends the session if the anchor closes.
@MainActor
final class SessionController {

    private final class Session {
        let window: OverlayWindow
        /// The full-screen window this session froze; nil for normal Spaces.
        let anchorWindowID: CGWindowID?
        var popup: TranslationPopup?
        var translateTask: Task<Void, Never>?
        var hiddenBySpaceChange = false

        init(window: OverlayWindow, anchorWindowID: CGWindowID?) {
            self.window = window
            self.anchorWindowID = anchorWindowID
        }
    }

    private let captureService = ScreenCaptureService()
    private let ocrService = OCRService()
    private let translationService = TranslationService(provider: DeepLProvider())
    private var sessions: [Session] = []
    private var spaceObserver: NSObjectProtocol?
    /// Global Esc hotkey — registered ONLY while an overlay is visible on the
    /// active Space, so Esc closes it without clicking it first (the overlay
    /// never takes keyboard focus by design) and behaves normally otherwise.
    private let escapeHotkey = HotkeyManager()
    private var escapeRegistered = false

    var isActive: Bool { !sessions.isEmpty }

    /// Hotkey behavior: toggle an overlay on the Space/screen under the mouse.
    /// Sessions on other Spaces are left untouched.
    func toggle() {
        let mouse = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: {
            NSMouseInRect(mouse, $0.frame, false)
        }) ?? NSScreen.main

        if let visibleHere = sessions.first(where: {
            isSessionVisible($0, on: targetScreen)
        }) {
            end(visibleHere)
            return
        }

        guard let screen = targetScreen else {
            showError(CaptureError.noDisplays.localizedDescription)
            return
        }
        Task { await begin(on: screen) }
    }

    private func isSessionVisible(_ session: Session, on screen: NSScreen?) -> Bool {
        guard !session.hiddenBySpaceChange else { return false }
        let onCurrentSpace: Bool
        if let anchor = session.anchorWindowID {
            onCurrentSpace = Self.isWindowOnScreen(anchor)
        } else {
            onCurrentSpace = session.window.isOnActiveSpace
        }
        guard onCurrentSpace else { return false }
        if let screen = screen {
            return session.window.frame.intersects(screen.frame)
        }
        return true
    }

    // MARK: - Session lifecycle

    private func begin(on screen: NSScreen) async {
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            showError(L10n.t(
                "Screen Recording permission is required. Grant it in " +
                "System Settings → Privacy & Security → Screen Recording, " +
                "then relaunch ScreenTranslator.",
                "画面収録の許可が必要です。システム設定 → プライバシーとセキュリティ → " +
                "画面収録 で許可し、ScreenTranslator を再起動してください。"))
            return
        }

        let capture: DisplayCapture
        do {
            capture = try await captureService.capture(screen: screen)
        } catch {
            showError(error.localizedDescription)
            return
        }

        // Is a full-screen app's window covering this screen right now?
        let anchorID = Self.frontFullScreenWindowID(on: screen)

        let window = OverlayWindow(screen: screen, capture: capture)
        let session = Session(window: window, anchorWindowID: anchorID)

        window.selectionView?.onSelection = { [weak self, weak session] text, rect in
            Task { @MainActor in
                guard let self = self, let session = session else { return }
                self.handleSelection(in: session, text: text, screenRect: rect)
            }
        }
        window.selectionView?.onDismiss = { [weak self, weak session] in
            Task { @MainActor in
                guard let self = self, let session = session else { return }
                self.end(session)
            }
        }

        // Show WITHOUT activating the app, then make the panel key.
        // A .nonactivatingPanel can become key and receive keyboard events
        // (Esc) without activating the app — so this does NOT trigger the
        // Space-switch yank bug (only NSApp.activate does).
        window.orderFrontRegardless()
        window.makeKey()
        sessions.append(session)

        if anchorID == nil {
            // Normal Space: bind the overlay to it shortly after display.
            Task { @MainActor [weak session] in
                try? await Task.sleep(nanoseconds: 300_000_000)
                session?.window.pinToCurrentSpace()
            }
        }
        // Observe Space changes while any session exists (full-screen sessions
        // need show/hide; all sessions need Esc-hotkey re-evaluation).
        ensureSpaceObserver()
        updateEscapeMonitoring()

        let languages = [AppSettings.shared.sourceLanguage]
        Task { [weak session] in
            do {
                let words = try await self.ocrService.recognizeWords(in: capture.image,
                                                                     languages: languages)
                await MainActor.run {
                    session?.window.selectionView?.wordBoxes = words
                }
            } catch {
                NSLog("ScreenTranslator OCR failed: \(error)")
            }
        }
    }

    private func end(_ session: Session) {
        session.translateTask?.cancel()
        session.translateTask = nil
        session.popup?.dismiss()
        session.popup = nil
        session.window.orderOut(nil)
        sessions.removeAll { $0 === session }
        removeSpaceObserverIfUnneeded()
        updateEscapeMonitoring()
    }

    func endAll() {
        for session in sessions {
            session.translateTask?.cancel()
            session.popup?.dismiss()
            session.window.orderOut(nil)
        }
        sessions.removeAll()
        removeSpaceObserverIfUnneeded()
        updateEscapeMonitoring()
    }

    // MARK: - Global Esc (no click needed)

    private func updateEscapeMonitoring() {
        let visibleSomewhere = sessions.contains { isSessionVisible($0, on: nil) }
        if visibleSomewhere && !escapeRegistered {
            escapeHotkey.onHotkey = { [weak self] in
                Task { @MainActor in
                    self?.endVisibleSession()
                }
            }
            escapeHotkey.register(keyCode: 53, modifiers: 0) // Esc, no modifiers
            escapeRegistered = true
        } else if !visibleSomewhere && escapeRegistered {
            escapeHotkey.unregister()
            escapeRegistered = false
        }
    }

    /// Esc closes the overlay the user is looking at: prefer the one on the
    /// screen under the mouse, else any session visible on the active Space.
    private func endVisibleSession() {
        let mouse = NSEvent.mouseLocation
        let mouseScreen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        if let session = sessions.first(where: { isSessionVisible($0, on: mouseScreen) })
            ?? sessions.first(where: { isSessionVisible($0, on: nil) }) {
            end(session)
        }
    }

    // MARK: - Space tracking for full-screen sessions

    private func ensureSpaceObserver() {
        guard spaceObserver == nil else { return }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.activeSpaceChanged()
            }
        }
    }

    private func removeSpaceObserverIfUnneeded() {
        guard sessions.isEmpty, let observer = spaceObserver else { return }
        NSWorkspace.shared.notificationCenter.removeObserver(observer)
        spaceObserver = nil
    }

    private func activeSpaceChanged() {
        defer { updateEscapeMonitoring() }
        for session in sessions {
            guard let anchor = session.anchorWindowID else { continue }
            if Self.isWindowOnScreen(anchor) {
                // Back on the session's Space: show the frozen overlay again.
                if session.hiddenBySpaceChange {
                    session.hiddenBySpaceChange = false
                    session.window.orderFrontRegardless()
                }
            } else if Self.windowExists(anchor) {
                // The session's Space is not the active one: hide the overlay
                // so it never shows over other Spaces.
                if !session.hiddenBySpaceChange {
                    session.hiddenBySpaceChange = true
                    session.popup?.dismiss()
                    session.window.orderOut(nil)
                }
            } else {
                // The full-screen window is gone (app quit / left full screen
                // while we were hidden) — the session has nothing to return to.
                end(session)
            }
        }
    }

    // MARK: - CGWindowList helpers

    /// The frontmost window covering (almost) the whole screen — i.e. a
    /// full-screen app's window — or nil if this looks like a normal desktop.
    private static func frontFullScreenWindowID(on screen: NSScreen) -> CGWindowID? {
        guard let primary = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements],
                kCGNullWindowID) as? [[String: Any]] else { return nil }

        let myPID = ProcessInfo.processInfo.processIdentifier
        // CGWindow bounds use a top-left global origin; Cocoa uses bottom-left.
        let target = CGRect(x: screen.frame.minX,
                            y: primary.frame.maxY - screen.frame.maxY,
                            width: screen.frame.width,
                            height: screen.frame.height)

        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  pid != Int32(myPID),
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  let number = info[kCGWindowNumber as String] as? NSNumber
            else { continue }

            // Full width and ≥90% height of the screen ≈ full-screen window.
            if abs(bounds.minX - target.minX) < 2,
               bounds.width >= target.width - 2,
               bounds.height >= target.height * 0.9 {
                return CGWindowID(truncating: number)
            }
        }
        return nil
    }

    private static func isWindowOnScreen(_ windowID: CGWindowID) -> Bool {
        guard let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
        return list.contains {
            ($0[kCGWindowNumber as String] as? NSNumber).map {
                CGWindowID(truncating: $0)
            } == windowID
        }
    }

    private static func windowExists(_ windowID: CGWindowID) -> Bool {
        guard let list = CGWindowListCopyWindowInfo(
            [.optionAll], kCGNullWindowID) as? [[String: Any]] else { return false }
        return list.contains {
            ($0[kCGWindowNumber as String] as? NSNumber).map {
                CGWindowID(truncating: $0)
            } == windowID
        }
    }

    // MARK: - Selection → translation

    private func handleSelection(in session: Session, text: String, screenRect: NSRect) {
        // Empty text = clicked empty space → just dismiss that session's popup.
        guard !text.isEmpty else {
            session.popup?.dismiss()
            return
        }

        if session.popup == nil {
            let popup = TranslationPopup()
            popup.pinsToSpace = (session.anchorWindowID == nil)
            session.popup = popup
        }
        session.popup?.showLoading(sourceText: text, near: screenRect)

        let settings = AppSettings.shared
        session.translateTask?.cancel()
        session.translateTask = Task { [weak session] in
            do {
                let translated = try await self.translationService.translate(
                    text,
                    sourceLanguage: settings.providerSourceLanguage,
                    targetLanguage: settings.targetLanguage)
                guard !Task.isCancelled else { return }
                session?.popup?.show(sourceText: text, translation: translated,
                                     near: screenRect)
            } catch {
                guard !Task.isCancelled else { return }
                session?.popup?.show(sourceText: text,
                                     translation: "⚠️ \(error.localizedDescription)",
                                     near: screenRect,
                                     canSave: false)
            }
        }
    }

    // MARK: - Errors

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "ScreenTranslator"
        alert.informativeText = message
        alert.runModal()
    }
}
