import AppKit
import CoreGraphics

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let triggerManager = TriggerManager()
    private let session = SessionController()
    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.applyAppearancePreference()
        setupMainMenu()
        applyTrigger()

        mainWindowController = MainWindowController(
            onSettingsSaved: { [weak self] in
                self?.applyTrigger()
                self?.setupMainMenu() // re-localize the menu
            },
            onCaptureRequested: { [weak self] in
                self?.session.toggle()
            },
            onReapplyTrigger: { [weak self] in
                self?.applyTrigger()
            }
        )
        mainWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        requestScreenRecordingPermissionIfNeeded()
    }

    /// Closing the main window keeps the app (and the trigger) running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Clicking the Dock icon reopens the main window.
    func applicationShouldHandleReopen(_ sender: NSApplication,
                                       hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            mainWindowController?.showWindow(nil)
            mainWindowController?.refreshStatus()
        }
        return true
    }

    // MARK: - Main menu
    // A regular (Dock) app needs a standard app menu: without it, ⌘Q would not
    // quit and — importantly — ⌘V could not paste the API key into the window.

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(
            title: L10n.t("About ScreenTranslator", "ScreenTranslator について"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(
            title: L10n.t("Quit ScreenTranslator", "ScreenTranslator を終了"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"))
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: L10n.t("Edit", "編集"))
        editMenu.addItem(NSMenuItem(title: L10n.t("Cut", "カット"),
                                    action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: L10n.t("Copy", "コピー"),
                                    action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: L10n.t("Paste", "ペースト"),
                                    action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: L10n.t("Select All", "すべてを選択"),
                                    action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }

    // MARK: - Trigger

    func applyTrigger() {
        triggerManager.onTrigger = { [weak self] in
            Task { @MainActor in
                self?.session.toggle()
            }
        }
        triggerManager.applySettings()
    }

    // MARK: - Permissions

    private func requestScreenRecordingPermissionIfNeeded() {
        if !CGPreflightScreenCaptureAccess() {
            // Triggers the one-time system consent prompt; the main window
            // shows the status and a shortcut to System Settings.
            CGRequestScreenCaptureAccess()
        }
    }
}
