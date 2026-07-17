import AppKit

/// One borderless overlay per display. Shows the frozen screenshot so the
/// desktop looks unchanged while the user selects words. The real windows
/// underneath are never touched.
///
/// This is a NON-ACTIVATING NSPanel (the Spotlight/launcher trick): panels
/// with .nonactivatingPanel can appear over other apps' FULL-SCREEN Spaces
/// and receive clicks/keys WITHOUT activating this app — a plain NSWindow
/// from a background app is never displayed over a full-screen Space, and
/// activating the app instead makes macOS switch Spaces (the yank bug).
final class OverlayWindow: NSPanel {

    override var canBecomeKey: Bool { true }

    init(screen: NSScreen, capture: DisplayCapture) {
        super.init(contentRect: screen.frame,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)

        setFrame(screen.frame, display: true)
        level = .screenSaver
        // Shown with .canJoinAllSpaces because that's the only reliable way for
        // a BACKGROUND app's window to join a full-screen Space at order-front
        // time (without it, macOS defers the window to a normal Space and it
        // only appears after leaving full screen). SessionController calls
        // pinToCurrentSpace() moments later, which binds the overlay to the
        // Space it landed on — so it never follows the user to other Spaces.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        isOpaque = true
        hasShadow = false
        isReleasedWhenClosed = false
        backgroundColor = .black
        acceptsMouseMovedEvents = true // needed for word hover highlighting
        hidesOnDeactivate = false      // panels default to hiding — never hide
        becomesKeyOnlyIfNeeded = false // accept key focus immediately so Esc
                                       // works without a first click (the
                                       // explicit makeKey() in SessionController
                                       // must not be resisted by the panel)

        // Pixel-exact background: the screenshot is set directly as CALayer
        // contents at the display's scale factor (GPU-composited, no CPU
        // resampling), so the frozen image is indistinguishable from the
        // live desktop — no blurring on enter/exit.
        let container = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
        container.wantsLayer = true

        let background = NSView(frame: container.bounds)
        background.wantsLayer = true
        background.layer?.contents = capture.image
        background.layer?.contentsGravity = .resize
        background.layer?.contentsScale = capture.scaleFactor
        background.autoresizingMask = [.width, .height]
        container.addSubview(background)

        let selectionView = SelectionView(
            frame: container.bounds,
            scaleFactor: capture.scaleFactor
        )
        selectionView.autoresizingMask = [.width, .height]
        container.addSubview(selectionView)

        contentView = container
    }

    var selectionView: SelectionView? {
        contentView?.subviews.compactMap { $0 as? SelectionView }.first
    }

    /// Bind the overlay to the Space it is currently displayed on.
    /// Called shortly after the window becomes visible.
    func pinToCurrentSpace() {
        collectionBehavior = [.stationary, .fullScreenAuxiliary]
    }
}
