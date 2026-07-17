import AppKit
import Carbon.HIToolbox
import GameController

/// Routes the user's chosen trigger — keyboard hotkey, mouse side button, or
/// game-controller button — to one callback. Exactly one trigger kind is
/// active at a time (from AppSettings.triggerKind).
///
/// Notes:
/// - Keyboard: Carbon RegisterEventHotKey (no permissions, event consumed).
/// - Mouse: NSEvent global+local monitors for .otherMouseDown. Only side/extra
///   buttons (buttonNumber >= 2) are allowed — left/right stay untouched.
///   Monitors cannot consume the click, so it also reaches the app under the
///   cursor (harmless for side buttons).
/// - Controller: GameController framework; works from the background
///   (GCController.shouldMonitorBackgroundEvents). Buttons are addressed by
///   their physicalInputProfile key (e.g. "Button A", "Left Shoulder").
@MainActor
final class TriggerManager {

    var onTrigger: (() -> Void)?

    private let hotkeyManager = HotkeyManager()
    private var mouseGlobalMonitor: Any?
    private var mouseLocalMonitor: Any?
    private var controllerConnectObserver: NSObjectProtocol?

    /// (Re)installs the trigger described by the current settings.
    func applySettings() {
        clearAll()
        let settings = AppSettings.shared
        switch settings.triggerKind {
        case "mouse":
            installMouseTrigger(button: settings.mouseButton)
        case "controller":
            installControllerTrigger(buttonKey: settings.controllerButton)
        default:
            hotkeyManager.onHotkey = { [weak self] in
                Task { @MainActor in self?.fire() }
            }
            hotkeyManager.register(keyCode: settings.hotkeyKeyCode,
                                   modifiers: settings.hotkeyModifiers)
        }
    }

    private func fire() {
        onTrigger?()
    }

    // MARK: - Teardown

    private func clearAll() {
        hotkeyManager.unregister()
        if let monitor = mouseGlobalMonitor {
            NSEvent.removeMonitor(monitor)
            mouseGlobalMonitor = nil
        }
        if let monitor = mouseLocalMonitor {
            NSEvent.removeMonitor(monitor)
            mouseLocalMonitor = nil
        }
        if let observer = controllerConnectObserver {
            NotificationCenter.default.removeObserver(observer)
            controllerConnectObserver = nil
        }
        for controller in GCController.controllers() {
            Self.clearHandlers(of: controller)
        }
    }

    static func clearHandlers(of controller: GCController) {
        for (_, button) in controller.physicalInputProfile.buttons {
            button.pressedChangedHandler = nil
        }
    }

    // MARK: - Mouse

    private func installMouseTrigger(button: Int) {
        guard button >= 2 else { return } // never hijack left/right click
        let handler: (NSEvent) -> Void = { [weak self] event in
            guard event.buttonNumber == button else { return }
            Task { @MainActor in self?.fire() }
        }
        // Global monitor: clicks while OTHER apps are frontmost.
        mouseGlobalMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: .otherMouseDown) { event in
            handler(event)
        }
        // Local monitor: clicks while THIS app is frontmost (e.g. on overlays).
        mouseLocalMonitor = NSEvent.addLocalMonitorForEvents(
            matching: .otherMouseDown) { event in
            handler(event)
            return event
        }
    }

    // MARK: - Controller

    private func installControllerTrigger(buttonKey: String) {
        GCController.shouldMonitorBackgroundEvents = true

        for controller in GCController.controllers() {
            configure(controller, buttonKey: buttonKey)
        }
        controllerConnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in
                self?.configure(controller, buttonKey: buttonKey)
            }
        }
    }

    private func configure(_ controller: GCController, buttonKey: String) {
        guard let button = controller.physicalInputProfile.buttons[buttonKey] else { return }
        button.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.fire() }
        }
    }
}
