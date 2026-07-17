import Foundation
import Carbon.HIToolbox

/// Non-secret settings, persisted as JSON under
/// ~/Library/Application Support/ScreenTranslator/settings.json.
/// The translation API key is stored separately in the Keychain (KeychainHelper).
final class AppSettings: Codable {

    static let shared = AppSettings.load()

    // MARK: - Stored settings (with defaults)

    /// App UI language: "en" or "ja".
    var appLanguage: String = "en"

    /// App appearance: "system" | "light" | "dark".
    var appearance: String = "system"

    /// Trigger kind: "keyboard" | "mouse" | "controller".
    var triggerKind: String = "keyboard"
    /// Carbon virtual key code. Default 17 = 'T'.
    var hotkeyKeyCode: UInt32 = 17
    /// Carbon modifier mask. Default cmdKey|shiftKey = ⌘⇧.
    var hotkeyModifiers: UInt32 = UInt32(cmdKey | shiftKey)
    /// NSEvent.buttonNumber for mouse triggers (2+ = side/extra buttons).
    var mouseButton: Int = 3
    /// GCInputButtonName-style key from physicalInputProfile.buttons.
    var controllerButton: String = "Button A"

    /// Vision OCR recognition language, e.g. "en-US", "ja-JP".
    var sourceLanguage: String = "en-US"
    /// Translation target language (DeepL code), e.g. "JA", "EN-US".
    var targetLanguage: String = "JA"
    /// Translation provider identifier.
    var provider: String = "DeepL"
    /// Popup auto-dismiss in seconds; 0 = never auto-dismiss.
    var popupAutoDismissSeconds: Double = 0

    // MARK: - Codable (tolerant: missing keys keep their defaults, so old
    // settings.json files survive app upgrades)

    private enum CodingKeys: String, CodingKey {
        case appLanguage, appearance, triggerKind, hotkeyKeyCode, hotkeyModifiers
        case mouseButton, controllerButton
        case sourceLanguage, targetLanguage, provider, popupAutoDismissSeconds
    }

    init() {}

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appLanguage = (try? c.decode(String.self, forKey: .appLanguage)) ?? appLanguage
        appearance = (try? c.decode(String.self, forKey: .appearance)) ?? appearance
        triggerKind = (try? c.decode(String.self, forKey: .triggerKind)) ?? triggerKind
        hotkeyKeyCode = (try? c.decode(UInt32.self, forKey: .hotkeyKeyCode)) ?? hotkeyKeyCode
        hotkeyModifiers = (try? c.decode(UInt32.self, forKey: .hotkeyModifiers)) ?? hotkeyModifiers
        mouseButton = (try? c.decode(Int.self, forKey: .mouseButton)) ?? mouseButton
        controllerButton = (try? c.decode(String.self, forKey: .controllerButton)) ?? controllerButton
        sourceLanguage = (try? c.decode(String.self, forKey: .sourceLanguage)) ?? sourceLanguage
        targetLanguage = (try? c.decode(String.self, forKey: .targetLanguage)) ?? targetLanguage
        provider = (try? c.decode(String.self, forKey: .provider)) ?? provider
        popupAutoDismissSeconds =
            (try? c.decode(Double.self, forKey: .popupAutoDismissSeconds)) ?? popupAutoDismissSeconds
    }

    // MARK: - Derived

    /// CJK text has no spaces between words; joining logic must not insert them.
    var usesCJKJoining: Bool {
        sourceLanguage.hasPrefix("ja") || sourceLanguage.hasPrefix("zh")
    }

    /// DeepL source_lang derived from the Vision language code.
    var providerSourceLanguage: String {
        let prefix = sourceLanguage.split(separator: "-").first.map(String.init) ?? sourceLanguage
        if prefix == "zh" { return "ZH" }
        return prefix.uppercased()
    }

    /// Human-readable description of the current trigger, localized.
    var triggerDescription: String {
        Self.describeTrigger(kind: triggerKind,
                             keyCode: hotkeyKeyCode,
                             modifiers: hotkeyModifiers,
                             mouseButton: mouseButton,
                             controllerButton: controllerButton)
    }

    static func describeTrigger(kind: String, keyCode: UInt32, modifiers: UInt32,
                                mouseButton: Int, controllerButton: String) -> String {
        switch kind {
        case "mouse":
            return L10n.t("Mouse button \(mouseButton + 1)",
                          "マウスボタン \(mouseButton + 1)")
        case "controller":
            return L10n.t("Controller: \(controllerButton)",
                          "コントローラー: \(controllerButton)")
        default:
            return hotkeyDisplayString(keyCode: keyCode, modifiers: modifiers)
        }
    }

    static func hotkeyDisplayString(keyCode: UInt32, modifiers: UInt32) -> String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        text += keyNames[keyCode] ?? "Key\(keyCode)"
        return text
    }

    /// Carbon virtual key code → display name (ANSI layout).
    static let keyNames: [UInt32: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H",
        34: "I", 38: "J", 40: "K", 37: "L", 46: "M", 45: "N", 31: "O", 35: "P",
        12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V", 13: "W", 7: "X",
        16: "Y", 6: "Z",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7",
        28: "8", 25: "9", 29: "0",
        49: "Space", 36: "Return", 48: "Tab", 51: "⌫", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        50: "`", 27: "-", 24: "=", 33: "[", 30: "]", 42: "\\",
        41: ";", 39: "'", 43: ",", 47: ".", 44: "/"
    ]

    /// F-keys may be used as a trigger without any modifier.
    static let functionKeyCodes: Set<UInt32> =
        [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]

    // MARK: - Persistence

    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory,
                                 in: .userDomainMask)[0]
            .appendingPathComponent("ScreenTranslator", isDirectory: true)
    }

    private static var fileURL: URL {
        directory.appendingPathComponent("settings.json")
    }

    static func load() -> AppSettings {
        guard let data = try? Data(contentsOf: fileURL),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: Self.directory,
                                                    withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(self)
            try data.write(to: Self.fileURL, options: .atomic)
        } catch {
            NSLog("ScreenTranslator: failed to save settings: \(error)")
        }
    }
}
