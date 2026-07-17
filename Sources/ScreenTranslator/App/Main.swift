import AppKit

@main
struct ScreenTranslatorApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular) // normal Dock app with a main window
        app.run()
    }
}
