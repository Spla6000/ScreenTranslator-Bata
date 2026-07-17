import Foundation

/// Minimal in-app localization: every UI string is written inline as an
/// (English, Japanese) pair. The app language is a normal setting and applies
/// immediately — no relaunch, independent of the system language.
enum L10n {
    static func t(_ en: String, _ ja: String) -> String {
        AppSettings.shared.appLanguage == "ja" ? ja : en
    }
}
