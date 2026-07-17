import AppKit
import Carbon.HIToolbox
import GameController

// MARK: - Claude-inspired adaptive theme
// Main: Claude app dark palette (warm dark grays, warm off-white text).
// Sub/accent: sky blue. Every color is DYNAMIC — it resolves for the current
// appearance, so the app supports Light (warm cream) and Dark seamlessly.

enum Theme {
    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }

    // Claude dark: #262624 bg / #30302E cards / #F0EEE6 text.
    // Claude light: #FAF9F5 cream bg / white cards / #33322E text.
    static let background = dynamic(
        light: NSColor(calibratedRed: 0.980, green: 0.976, blue: 0.961, alpha: 1),
        dark: NSColor(calibratedRed: 0.149, green: 0.149, blue: 0.141, alpha: 1))
    static let card = dynamic(
        light: .white,
        dark: NSColor(calibratedRed: 0.188, green: 0.188, blue: 0.180, alpha: 1))
    static let cardStroke = dynamic(
        light: NSColor(calibratedRed: 0.898, green: 0.890, blue: 0.855, alpha: 1),
        dark: NSColor(white: 1, alpha: 0.08))
    static let input = dynamic(
        light: NSColor(calibratedRed: 0.941, green: 0.933, blue: 0.902, alpha: 1),
        dark: NSColor(calibratedRed: 0.125, green: 0.125, blue: 0.118, alpha: 1))
    static let textPrimary = dynamic(
        light: NSColor(calibratedRed: 0.200, green: 0.196, blue: 0.180, alpha: 1),
        dark: NSColor(calibratedRed: 0.941, green: 0.933, blue: 0.902, alpha: 1))
    static let textSecondary = dynamic(
        light: NSColor(calibratedRed: 0.451, green: 0.447, blue: 0.424, alpha: 1),
        dark: NSColor(calibratedRed: 0.651, green: 0.639, blue: 0.604, alpha: 1))

    // Sub theme: sky blue sampled from the app icon
    // (panel #BEE0FA, navy text #173A56).
    static let accent = dynamic(
        light: NSColor(calibratedRed: 0.659, green: 0.831, blue: 0.961, alpha: 1), // #A8D4F5
        dark: NSColor(calibratedRed: 0.745, green: 0.878, blue: 0.980, alpha: 1))  // #BEE0FA
    static let onAccent = dynamic(
        light: NSColor(calibratedRed: 0.090, green: 0.227, blue: 0.337, alpha: 1), // #173A56
        dark: NSColor(calibratedRed: 0.090, green: 0.227, blue: 0.337, alpha: 1))
    /// Sky blue for TEXT (deeper in light mode so it reads on cream/white).
    static let accentText = dynamic(
        light: NSColor(calibratedRed: 0.133, green: 0.451, blue: 0.659, alpha: 1), // #2273A8
        dark: NSColor(calibratedRed: 0.560, green: 0.800, blue: 0.960, alpha: 1))  // #8FCCF5

    static let red = dynamic(
        light: NSColor(calibratedRed: 0.851, green: 0.188, blue: 0.212, alpha: 1),
        dark: NSColor(calibratedRed: 0.949, green: 0.373, blue: 0.396, alpha: 1))
    static let green = dynamic(
        light: NSColor(calibratedRed: 0.180, green: 0.620, blue: 0.357, alpha: 1),
        dark: NSColor(calibratedRed: 0.231, green: 0.710, blue: 0.435, alpha: 1))

    /// Applies the user's appearance choice app-wide ("system"|"light"|"dark").
    static func applyAppearancePreference() {
        switch AppSettings.shared.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil // follow the system
        }
    }

    /// Small uppercase section header.
    static func sectionHeader(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.attributedStringValue = NSAttributedString(
            string: text.uppercased(),
            attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold),
                         .foregroundColor: textSecondary,
                         .kern: 0.6])
        return label
    }

    /// Card title (e.g. "Start shortcut").
    static func cardTitle(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        label.textColor = textPrimary
        return label
    }

    /// Secondary helper/explanatory text.
    static func helper(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = NSFont.systemFont(ofSize: 11)
        label.textColor = textSecondary
        return label
    }

    /// Wraps a view in a rounded card with padding.
    static func card(_ content: NSView, padding: CGFloat = 14,
                     cornerRadius: CGFloat = 10) -> NSView {
        let box = NSView()
        box.wantsLayer = true
        box.layer?.backgroundColor = card.cgColor
        box.layer?.cornerRadius = cornerRadius
        box.layer?.borderWidth = 1
        box.layer?.borderColor = cardStroke.cgColor
        content.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: box.topAnchor, constant: padding),
            content.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -padding),
            content.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: padding),
            content.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -padding)
        ])
        return box
    }

    /// Filled rounded button.
    static func filledButton(title: String, fill: NSColor, textColor: NSColor,
                             target: AnyObject?, action: Selector?,
                             minWidth: CGFloat = 140) -> NSButton {
        let button = NSButton(title: "", target: target, action: action)
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.backgroundColor = fill.cgColor
        button.layer?.cornerRadius = 8
        button.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                         .foregroundColor: textColor])
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 38).isActive = true
        button.widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth).isActive = true
        return button
    }

    static func rowLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.textColor = textSecondary
        label.alignment = .right
        return label
    }
}

/// A top-anchored, flipped container for scroll views.
private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// A single top-tab: an SF Symbol icon centered above a label, in a rounded
/// pill. Built as a custom view so the icon and label are always perfectly
/// centered (NSButton's image+title centering is unreliable at small sizes).
@MainActor
private final class TabItem: NSView {
    let imageView = NSImageView()
    let label = NSTextField(labelWithString: "")
    private let onSelect: () -> Void

    init(symbol: String, title: String, onSelect: @escaping () -> Void) {
        self.onSelect = onSelect
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8
        translatesAutoresizingMaskIntoConstraints = false

        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        imageView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
            .withSymbolConfiguration(config)
        imageView.imageScaling = .scaleProportionallyDown
        imageView.translatesAutoresizingMaskIntoConstraints = false

        label.stringValue = title
        label.alignment = .center
        label.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [imageView, label])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 50),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 20),
            imageView.heightAnchor.constraint(equalToConstant: 18)
        ])

        addGestureRecognizer(NSClickGestureRecognizer(target: self,
                                                      action: #selector(handleClick)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func handleClick() { onSelect() }
}

/// The app's single main window — a narrow, tall window with purpose-oriented
/// top tabs (Translate · Vocabulary · Languages · Settings). Every setting is
/// saved as soon as it changes, so there is no "Save" wall to worry about.
@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate,
                                  NSTextFieldDelegate {

    private let onSettingsSaved: () -> Void
    private let onCaptureRequested: () -> Void
    private let onReapplyTrigger: () -> Void

    // (label, Vision recognition language code)
    private static let sourceLanguages: [(String, String)] = [
        ("English", "en-US"),
        ("Japanese 日本語", "ja-JP"),
        ("Chinese Simplified 简体", "zh-Hans"),
        ("Chinese Traditional 繁體", "zh-Hant"),
        ("Korean 한국어", "ko-KR"),
        ("French", "fr-FR"),
        ("German", "de-DE"),
        ("Spanish", "es-ES"),
        ("Italian", "it-IT"),
        ("Portuguese", "pt-BR"),
        ("Russian", "ru-RU"),
        ("Ukrainian", "uk-UA")
    ]

    // (label, DeepL target code)
    private static let targetLanguages: [(String, String)] = [
        ("Japanese 日本語", "JA"),
        ("English (US)", "EN-US"),
        ("English (UK)", "EN-GB"),
        ("Chinese 中文", "ZH"),
        ("Korean 한국어", "KO"),
        ("French", "FR"),
        ("German", "DE"),
        ("Spanish", "ES"),
        ("Italian", "IT"),
        ("Portuguese (BR)", "PT-BR"),
        ("Russian", "RU"),
        ("Ukrainian", "UK")
    ]

    private static let appLanguages: [(String, String)] = [
        ("English", "en"),
        ("日本語", "ja")
    ]

    private static let dismissValues: [Double] = [0, 3, 5, 10]
    private static let appearanceValues = ["system", "light", "dark"]

    // Default trigger options: (label, keyCode, carbonModifiers)
    private static let hotkeyPresets: [(String, UInt32, UInt32)] = [
        ("⌘⇧T", 17, UInt32(cmdKey | shiftKey)),
        ("⌘⇧E", 14, UInt32(cmdKey | shiftKey)),
        ("⌘⇧X", 7, UInt32(cmdKey | shiftKey)),
        ("⌃⌥T", 17, UInt32(controlKey | optionKey)),
        ("F6", 97, 0)
    ]

    // MARK: - Tabs

    private enum Tab: Int, CaseIterable {
        case translate, vocabulary, languages, settings
    }
    private var currentTab: Tab = .translate
    private var tabItems: [TabItem] = []
    private let contentContainer = NSView()
    private var tabViews: [Tab: NSView] = [:]
    private var vocabularyVC = VocabularyViewController()

    // MARK: - Controls

    private let permissionLabel = NSTextField(wrappingLabelWithString: "")
    private let permissionButton = NSButton(title: "", target: nil, action: nil)
    private var permissionCard: NSView?
    private let readyLabel = NSTextField(labelWithString: "")
    private let hotkeyInfoLabel = NSTextField(wrappingLabelWithString: "")
    private let languagePopup = NSPopUpButton()
    private let appearancePopup = NSPopUpButton()
    private let triggerValueLabel = NSTextField(labelWithString: "")
    private let presetsPopup = NSPopUpButton(frame: .zero, pullsDown: true)
    private let changeTriggerButton = NSButton(title: "", target: nil, action: nil)
    private let sourcePopup = NSPopUpButton()
    private let targetPopup = NSPopUpButton()
    private let apiKeyField = NSSecureTextField()
    private let dismissPopup = NSPopUpButton()
    private let toastLabel = NSTextField(labelWithString: "")

    // MARK: - Pending trigger (applied immediately once chosen)

    private var pendingTriggerKind = "keyboard"
    private var pendingKeyCode: UInt32 = 17
    private var pendingModifiers: UInt32 = UInt32(cmdKey | shiftKey)
    private var pendingMouseButton = 3
    private var pendingControllerButton = "Button A"

    // MARK: - Recording state

    private var isRecording = false
    private var recordMonitors: [Any] = []
    private var recordControllerObserver: NSObjectProtocol?
    private var appearanceObservation: NSKeyValueObservation?
    private var toastWorkItem: DispatchWorkItem?

    init(onSettingsSaved: @escaping () -> Void,
         onCaptureRequested: @escaping () -> Void,
         onReapplyTrigger: @escaping () -> Void) {
        self.onSettingsSaved = onSettingsSaved
        self.onCaptureRequested = onCaptureRequested
        self.onReapplyTrigger = onReapplyTrigger
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
        window.title = "ScreenTranslator"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = Theme.background
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 440, height: 640))
        window.minSize = NSSize(width: 420, height: 560)
        window.center()
        super.init(window: window)
        window.delegate = self
        apiKeyField.delegate = self
        rebuildUI()
        appearanceObservation = window.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in
                self?.rebuildUI()
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Builds (or rebuilds, e.g. after a language change) the whole UI.
    func rebuildUI() {
        window?.contentView = NSView()
        if let appearance = window?.effectiveAppearance {
            appearance.performAsCurrentDrawingAppearance {
                self.buildChrome()
            }
        } else {
            buildChrome()
        }
        loadValues()
        selectTab(currentTab)
        refreshStatus()
    }

    // MARK: - Chrome (header + tab bar + content container)

    private func buildChrome() {
        guard let contentView = window?.contentView else { return }
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = Theme.background.cgColor

        // contentContainer is reused across rebuilds (appearance/language change);
        // clear any views left over from a previous build so old tab content can't
        // linger underneath the current tab.
        contentContainer.subviews.forEach { $0.removeFromSuperview() }

        // Rebuild the vocabulary view too. Its card/button use layer colors that
        // are resolved once (a cgColor snapshot), so a reused instance would keep
        // the previous appearance's colors after a light/dark switch.
        vocabularyVC = VocabularyViewController()

        let titleLabel = NSTextField(labelWithString: "ScreenTranslator")
        titleLabel.font = NSFont.systemFont(ofSize: 15, weight: .bold)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.alignment = .center

        // Tab bar
        tabItems = [
            makeTabItem("text.viewfinder", L10n.t("Translate", "翻訳"), .translate),
            makeTabItem("book.closed", L10n.t("Vocabulary", "単語帳"), .vocabulary),
            makeTabItem("globe", L10n.t("Languages", "言語"), .languages),
            makeTabItem("gearshape", L10n.t("Settings", "設定"), .settings)
        ]
        let tabBar = NSStackView(views: tabItems)
        tabBar.orientation = .horizontal
        tabBar.distribution = .fillEqually
        tabBar.spacing = 4

        let divider = NSBox()
        divider.boxType = .separator

        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        toastLabel.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        toastLabel.textColor = Theme.green
        toastLabel.alignment = .center
        toastLabel.stringValue = ""

        // Build tab content
        tabViews = [
            .translate: buildTranslateTab(),
            .vocabulary: buildVocabularyTab(),
            .languages: buildLanguagesTab(),
            .settings: buildSettingsTab()
        ]
        for (_, view) in tabViews {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.isHidden = true
            contentContainer.addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
                view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
                view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor)
            ])
        }

        let root = NSStackView(views: [titleLabel, tabBar, divider, contentContainer, toastLabel])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.setCustomSpacing(10, after: titleLabel)
        root.setCustomSpacing(0, after: tabBar)
        root.setCustomSpacing(12, after: divider)
        root.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(root)

        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 34),
            root.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            root.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            root.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            titleLabel.widthAnchor.constraint(equalTo: root.widthAnchor),
            tabBar.widthAnchor.constraint(equalTo: root.widthAnchor),
            divider.widthAnchor.constraint(equalTo: root.widthAnchor),
            contentContainer.widthAnchor.constraint(equalTo: root.widthAnchor),
            toastLabel.widthAnchor.constraint(equalTo: root.widthAnchor)
        ])
    }

    private func makeTabItem(_ symbol: String, _ title: String, _ tab: Tab) -> TabItem {
        TabItem(symbol: symbol, title: title) { [weak self] in
            self?.selectTab(tab)
        }
    }

    private func updateTabStyles() {
        // Resolve the pill's cgColor under the window's real appearance. This
        // method runs outside a drawing cycle, where a dynamic NSColor's cgColor
        // would otherwise resolve against the wrong (default) appearance — which
        // left the selected tab's pill dark in Light mode.
        let appearance = window?.effectiveAppearance ?? NSApp.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            for (index, item) in tabItems.enumerated() {
                let selected = index == currentTab.rawValue
                item.imageView.contentTintColor =
                    selected ? Theme.accentText : Theme.textSecondary
                item.layer?.backgroundColor =
                    selected ? Theme.input.cgColor : NSColor.clear.cgColor
                item.label.textColor = selected ? Theme.textPrimary : Theme.textSecondary
                item.label.font = NSFont.systemFont(ofSize: 11,
                                                    weight: selected ? .semibold : .medium)
            }
        }
    }

    private func selectTab(_ tab: Tab) {
        saveAPIKeyIfNeeded()
        currentTab = tab
        for (key, view) in tabViews {
            view.isHidden = (key != tab)
        }
        updateTabStyles()
        if tab == .vocabulary {
            vocabularyVC.reload()
        }
        if tab == .translate {
            refreshStatus()
        }
    }

    // MARK: - Tab: Translate

    private func buildTranslateTab() -> NSView {
        let heroButton = NSButton(title: "", target: self, action: #selector(captureTapped))
        heroButton.isBordered = false
        heroButton.wantsLayer = true
        heroButton.layer?.backgroundColor = Theme.accent.cgColor
        heroButton.layer?.cornerRadius = 12
        heroButton.attributedTitle = NSAttributedString(
            string: L10n.t("Translate My Screen", "画面を翻訳"),
            attributes: [.font: NSFont.systemFont(ofSize: 16, weight: .bold),
                         .foregroundColor: Theme.onAccent])
        heroButton.translatesAutoresizingMaskIntoConstraints = false
        heroButton.heightAnchor.constraint(equalToConstant: 60).isActive = true

        hotkeyInfoLabel.font = NSFont.systemFont(ofSize: 12)
        hotkeyInfoLabel.textColor = Theme.textSecondary
        hotkeyInfoLabel.alignment = .center

        // Permission (only shown when NOT granted)
        permissionLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        permissionLabel.textColor = Theme.textPrimary
        permissionButton.title = L10n.t("Open System Settings", "システム設定を開く")
        permissionButton.target = self
        permissionButton.action = #selector(openScreenRecordingSettings)
        permissionButton.bezelStyle = .rounded
        permissionButton.controlSize = .small
        let permissionStack = NSStackView(views: [permissionLabel, permissionButton])
        permissionStack.orientation = .vertical
        permissionStack.alignment = .leading
        permissionStack.spacing = 8
        let permCard = Theme.card(permissionStack, padding: 12)
        permCard.translatesAutoresizingMaskIntoConstraints = false
        permissionCard = permCard

        readyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        readyLabel.textColor = Theme.green
        readyLabel.alignment = .center

        // How it works
        let stepsTitle = Theme.cardTitle(L10n.t("How it works", "使い方"))
        let stepRows = [
            stepRow("1", L10n.t("Click the button above (or press your shortcut) to freeze the screen.",
                                "上のボタンを押す（またはショートカットを押す）と画面が固定されます。")),
            stepRow("2", L10n.t("Drag over the text you want to understand.",
                                "意味を知りたい文字の上をドラッグします。")),
            stepRow("3", L10n.t("The translation pops up. Tap ☆ Save to keep it in Vocabulary.",
                                "翻訳が表示されます。☆ 保存 を押すと単語帳に残せます。"))
        ]
        let steps = NSStackView(views: [stepsTitle] + stepRows)
        steps.orientation = .vertical
        steps.alignment = .leading
        steps.spacing = 10
        stepsTitle.widthAnchor.constraint(equalTo: steps.widthAnchor).isActive = true
        for row in stepRows {
            row.widthAnchor.constraint(equalTo: steps.widthAnchor).isActive = true
        }
        let stepsCard = Theme.card(steps)
        stepsCard.translatesAutoresizingMaskIntoConstraints = false

        let footnote = Theme.helper(L10n.t(
            "Closing this window keeps the app running — your shortcut still works.",
            "このウィンドウを閉じてもアプリは動き続け、ショートカットは有効です。"))

        let stack = NSStackView(views: [
            heroButton, hotkeyInfoLabel, readyLabel, permCard, stepsCard, footnote
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.setCustomSpacing(6, after: heroButton)
        stack.setCustomSpacing(16, after: hotkeyInfoLabel)
        stack.setCustomSpacing(16, after: readyLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor),
            heroButton.widthAnchor.constraint(equalTo: stack.widthAnchor),
            hotkeyInfoLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            readyLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            permCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stepsCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            footnote.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        return container
    }

    private func stepRow(_ number: String, _ text: String) -> NSView {
        // A circle with the number centered on BOTH axes (an NSTextField alone
        // does not vertically center its text within a taller frame).
        let badge = NSView()
        badge.wantsLayer = true
        badge.layer?.backgroundColor = Theme.accent.cgColor
        badge.layer?.cornerRadius = 11
        badge.translatesAutoresizingMaskIntoConstraints = false
        let numberLabel = NSTextField(labelWithString: number)
        numberLabel.font = NSFont.systemFont(ofSize: 12, weight: .bold)
        numberLabel.textColor = Theme.onAccent
        numberLabel.alignment = .center
        numberLabel.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(numberLabel)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 22),
            badge.heightAnchor.constraint(equalToConstant: 22),
            numberLabel.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            numberLabel.centerYAnchor.constraint(equalTo: badge.centerYAnchor)
        ])

        let label = NSTextField(wrappingLabelWithString: text)
        label.font = NSFont.systemFont(ofSize: 12)
        label.textColor = Theme.textPrimary
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let row = NSStackView(views: [badge, label])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 10
        return row
    }

    // MARK: - Tab: Vocabulary

    private func buildVocabularyTab() -> NSView {
        let view = vocabularyVC.view
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }

    // MARK: - Tab: Languages

    private func buildLanguagesTab() -> NSView {
        sourcePopup.removeAllItems()
        sourcePopup.addItems(withTitles: Self.sourceLanguages.map { $0.0 })
        sourcePopup.target = self
        sourcePopup.action = #selector(languageSettingChanged)
        targetPopup.removeAllItems()
        targetPopup.addItems(withTitles: Self.targetLanguages.map { $0.0 })
        targetPopup.target = self
        targetPopup.action = #selector(languageSettingChanged)

        let intro = Theme.helper(L10n.t(
            "Pick the language you see on the screen, and the language you want it turned into.",
            "画面に表示されている言語と、翻訳したい言語を選んでください。"))

        let readingTitle = Theme.cardTitle(L10n.t("I'm reading", "読んでいる言語"))
        let readingHelp = Theme.helper(L10n.t("The language of the text on your screen.",
                                              "画面上の文字の言語です。"))
        let readingCard = Theme.card(vStack([readingTitle, sourcePopup, readingHelp], spacing: 8))
        readingCard.translatesAutoresizingMaskIntoConstraints = false

        let intoTitle = Theme.cardTitle(L10n.t("Translate into", "翻訳する言語"))
        let intoHelp = Theme.helper(L10n.t("The language you want to read it in.",
                                           "あなたが読みたい言語です。"))
        let intoCard = Theme.card(vStack([intoTitle, targetPopup, intoHelp], spacing: 8))
        intoCard.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [intro, readingCard, intoCard])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.setCustomSpacing(4, after: intro)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor),
            intro.widthAnchor.constraint(equalTo: stack.widthAnchor),
            readingCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            intoCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            sourcePopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            targetPopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 220)
        ])
        return container
    }

    // MARK: - Tab: Settings

    private func buildSettingsTab() -> NSView {
        // Shortcut card
        triggerValueLabel.font = NSFont.monospacedSystemFont(ofSize: 16, weight: .bold)
        triggerValueLabel.textColor = Theme.accentText
        presetsPopup.removeAllItems()
        presetsPopup.addItem(withTitle: L10n.t("Presets", "プリセット"))
        presetsPopup.addItems(withTitles: Self.hotkeyPresets.map { $0.0 })
        presetsPopup.target = self
        presetsPopup.action = #selector(presetSelected)
        (presetsPopup.cell as? NSPopUpButtonCell)?.controlSize = .small
        changeTriggerButton.title = L10n.t("Set custom…", "カスタム…")
        changeTriggerButton.target = self
        changeTriggerButton.action = #selector(changeTriggerTapped)
        changeTriggerButton.controlSize = .small
        changeTriggerButton.bezelStyle = .rounded
        let triggerRow = NSStackView(views: [presetsPopup, changeTriggerButton])
        triggerRow.orientation = .horizontal
        triggerRow.spacing = 8

        let shortcutTitle = Theme.cardTitle(L10n.t("Start shortcut", "開始ショートカット"))
        let shortcutHelp = Theme.helper(L10n.t(
            "Press this anytime to freeze the screen and translate. It can be a key combo, a mouse side button, or a game controller button.",
            "いつでもこれを押すと画面を固定して翻訳できます。キーの組み合わせ・マウスのサイドボタン・ゲームコントローラーのボタンが使えます。"))
        let shortcutCard = Theme.card(vStack(
            [shortcutTitle, triggerValueLabel, triggerRow, shortcutHelp], spacing: 8))
        shortcutCard.translatesAutoresizingMaskIntoConstraints = false

        // Translation service card
        let serviceTitle = Theme.cardTitle(L10n.t("Translation service", "翻訳サービス"))
        let providerLine = NSTextField(labelWithString: "DeepL")
        providerLine.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        providerLine.textColor = Theme.textPrimary
        apiKeyField.placeholderString = L10n.t("Paste your DeepL key here",
                                               "DeepL キーをここに貼り付け")
        apiKeyField.font = NSFont.systemFont(ofSize: 13)
        let getKeyButton = NSButton(title: L10n.t("Get a free key", "無料キーを取得"),
                                    target: self, action: #selector(openDeepLSignup))
        getKeyButton.bezelStyle = .rounded
        getKeyButton.controlSize = .small
        getKeyButton.font = NSFont.systemFont(ofSize: 11)
        let serviceHelp = Theme.helper(L10n.t(
            "A free DeepL key lets the app translate. Get one, then paste it above. It's stored safely in your Mac's Keychain.",
            "無料の DeepL キーがあれば翻訳できます。取得して上に貼り付けてください。キーは Mac のキーチェーンに安全に保存されます。"))
        let serviceCard = Theme.card(vStack(
            [serviceTitle, providerLine, apiKeyField, getKeyButton, serviceHelp], spacing: 8))
        serviceCard.translatesAutoresizingMaskIntoConstraints = false

        // Popup timing card
        dismissPopup.removeAllItems()
        dismissPopup.addItems(withTitles: Self.dismissValues.map { value in
            value == 0
                ? L10n.t("Stay until I close it", "閉じるまで表示")
                : L10n.t("Hide after \(Int(value)) seconds", "\(Int(value)) 秒後に消す")
        })
        dismissPopup.target = self
        dismissPopup.action = #selector(languageSettingChanged)
        let timingTitle = Theme.cardTitle(L10n.t("Translation popup", "翻訳ポップアップ"))
        let timingCard = Theme.card(vStack([timingTitle, dismissPopup], spacing: 8))
        timingCard.translatesAutoresizingMaskIntoConstraints = false

        // Appearance card
        languagePopup.removeAllItems()
        languagePopup.addItems(withTitles: Self.appLanguages.map { $0.0 })
        languagePopup.target = self
        languagePopup.action = #selector(appLanguageChanged)
        appearancePopup.removeAllItems()
        appearancePopup.addItems(withTitles: [
            L10n.t("Match system", "システムに合わせる"),
            L10n.t("Light", "ライト"),
            L10n.t("Dark", "ダーク")
        ])
        appearancePopup.target = self
        appearancePopup.action = #selector(appearanceChanged)
        let appearanceTitle = Theme.cardTitle(L10n.t("Appearance & language", "外観と言語"))
        let appearanceGrid = NSGridView(views: [
            [Theme.rowLabel(L10n.t("Theme", "テーマ")), appearancePopup],
            [Theme.rowLabel(L10n.t("App language", "アプリの言語")), languagePopup]
        ])
        appearanceGrid.rowSpacing = 10
        appearanceGrid.columnSpacing = 12
        appearanceGrid.column(at: 0).xPlacement = .trailing
        let appearanceCard = Theme.card(vStack([appearanceTitle, appearanceGrid], spacing: 10))
        appearanceCard.translatesAutoresizingMaskIntoConstraints = false

        // Quit
        let quitButton = NSButton(title: "", target: NSApp,
                                  action: #selector(NSApplication.terminate(_:)))
        quitButton.isBordered = false
        quitButton.attributedTitle = NSAttributedString(
            string: L10n.t("Quit ScreenTranslator", "ScreenTranslator を終了"),
            attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                         .foregroundColor: Theme.red])

        let stack = NSStackView(views: [
            shortcutCard, serviceCard, timingCard, appearanceCard, quitButton
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.setCustomSpacing(20, after: appearanceCard)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            shortcutCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            serviceCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            timingCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            appearanceCard.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        return verticalScroll(content)
    }

    // MARK: - Layout helpers

    private func vStack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        // Stretch labels and popups to the card width so wrapping text wraps.
        for view in views where view is NSTextField || view is NSPopUpButton {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        return stack
    }

    private func verticalScroll(_ content: NSView) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: doc.topAnchor),
            content.bottomAnchor.constraint(equalTo: doc.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: doc.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: doc.trailingAnchor)
        ])
        scroll.documentView = doc
        NSLayoutConstraint.activate([
            doc.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            doc.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            doc.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            doc.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor)
        ])
        return scroll
    }

    // MARK: - State

    private func loadValues() {
        let settings = AppSettings.shared

        pendingTriggerKind = settings.triggerKind
        pendingKeyCode = settings.hotkeyKeyCode
        pendingModifiers = settings.hotkeyModifiers
        pendingMouseButton = settings.mouseButton
        pendingControllerButton = settings.controllerButton

        if let index = Self.appLanguages.firstIndex(where: { $0.1 == settings.appLanguage }) {
            languagePopup.selectItem(at: index)
        }
        if let index = Self.appearanceValues.firstIndex(of: settings.appearance) {
            appearancePopup.selectItem(at: index)
        }
        if let index = Self.sourceLanguages.firstIndex(where: { $0.1 == settings.sourceLanguage }) {
            sourcePopup.selectItem(at: index)
        }
        if let index = Self.targetLanguages.firstIndex(where: { $0.1 == settings.targetLanguage }) {
            targetPopup.selectItem(at: index)
        }
        if let index = Self.dismissValues.firstIndex(of: settings.popupAutoDismissSeconds) {
            dismissPopup.selectItem(at: index)
        }
        apiKeyField.stringValue = KeychainHelper.loadAPIKey() ?? ""
        updateTriggerLabel()
    }

    private func updateTriggerLabel() {
        triggerValueLabel.stringValue = AppSettings.describeTrigger(
            kind: pendingTriggerKind,
            keyCode: pendingKeyCode,
            modifiers: pendingModifiers,
            mouseButton: pendingMouseButton,
            controllerButton: pendingControllerButton)
    }

    /// Refreshes trigger reminder + permission status (also on window reopen).
    func refreshStatus() {
        let description = AppSettings.shared.triggerDescription
        hotkeyInfoLabel.stringValue = L10n.t(
            "or press \(description) anytime",
            "または いつでも \(description)")

        if CGPreflightScreenCaptureAccess() {
            readyLabel.stringValue = L10n.t("✓ Ready to translate", "✓ 翻訳の準備ができました")
            readyLabel.isHidden = false
            permissionCard?.isHidden = true
        } else {
            permissionLabel.stringValue = L10n.t(
                "⚠️ ScreenTranslator needs permission to see your screen. Turn it on, then quit and reopen the app.",
                "⚠️ 画面を読み取る許可が必要です。オンにしてから、アプリを一度終了して開き直してください。")
            permissionButton.isHidden = false
            readyLabel.isHidden = true
            permissionCard?.isHidden = false
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        refreshStatus()
    }

    func windowWillClose(_ notification: Notification) {
        if isRecording { cancelRecording() }
        saveAPIKeyIfNeeded()
    }

    // MARK: - Auto-save handlers

    private func commitSettings() {
        let settings = AppSettings.shared
        settings.appLanguage = Self.appLanguages[max(0, languagePopup.indexOfSelectedItem)].1
        settings.appearance = Self.appearanceValues[max(0, appearancePopup.indexOfSelectedItem)]
        settings.triggerKind = pendingTriggerKind
        settings.hotkeyKeyCode = pendingKeyCode
        settings.hotkeyModifiers = pendingModifiers
        settings.mouseButton = pendingMouseButton
        settings.controllerButton = pendingControllerButton
        settings.sourceLanguage = Self.sourceLanguages[max(0, sourcePopup.indexOfSelectedItem)].1
        settings.targetLanguage = Self.targetLanguages[max(0, targetPopup.indexOfSelectedItem)].1
        settings.provider = "DeepL"
        settings.popupAutoDismissSeconds =
            Self.dismissValues[max(0, dismissPopup.indexOfSelectedItem)]
        settings.save()
    }

    @objc private func languageSettingChanged() {
        commitSettings()
        showSaved()
    }

    @objc private func appearanceChanged() {
        commitSettings()
        Theme.applyAppearancePreference() // KVO on effectiveAppearance rebuilds if it changes
        showSaved()
    }

    @objc private func appLanguageChanged() {
        commitSettings()
        onSettingsSaved()  // re-localize the app menu
        rebuildUI()        // re-render every label in the new language
        showSaved()
    }

    private func saveAPIKeyIfNeeded() {
        let key = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let existing = KeychainHelper.loadAPIKey() ?? ""
        guard key != existing else { return }
        if key.isEmpty {
            KeychainHelper.deleteAPIKey()
        } else {
            KeychainHelper.saveAPIKey(key)
        }
    }

    /// NSTextFieldDelegate — persist the API key when the field loses focus.
    func controlTextDidEndEditing(_ obj: Notification) {
        guard (obj.object as? NSSecureTextField) === apiKeyField else { return }
        saveAPIKeyIfNeeded()
        showSaved()
    }

    private func showSaved() {
        toastWorkItem?.cancel()
        toastLabel.stringValue = L10n.t("✓ Saved", "✓ 保存しました")
        let work = DispatchWorkItem { [weak self] in
            self?.toastLabel.stringValue = ""
        }
        toastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    // MARK: - Trigger presets

    @objc private func presetSelected() {
        if isRecording { cancelRecording() }
        let index = presetsPopup.indexOfSelectedItem - 1 // item 0 is the title
        guard index >= 0, index < Self.hotkeyPresets.count else { return }
        let preset = Self.hotkeyPresets[index]
        pendingTriggerKind = "keyboard"
        pendingKeyCode = preset.1
        pendingModifiers = preset.2
        applyTriggerNow()
    }

    // MARK: - Trigger recording

    @objc private func changeTriggerTapped() {
        if isRecording {
            cancelRecording()
            return
        }
        isRecording = true
        changeTriggerButton.title = L10n.t("Cancel", "キャンセル")
        triggerValueLabel.stringValue = L10n.t(
            "Press keys / mouse / controller…",
            "キー／マウス／コントローラーを押してください…")

        // Keyboard
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            guard let self = self, self.isRecording else { return event }
            let keyCode = UInt32(event.keyCode)
            if keyCode == 53 { // Esc cancels
                self.cancelRecording()
                return nil
            }
            let modifiers = Self.carbonModifiers(from: event.modifierFlags)
            if modifiers == 0 && !AppSettings.functionKeyCodes.contains(keyCode) {
                self.triggerValueLabel.stringValue = L10n.t(
                    "Add a modifier (⌘⌥⌃⇧) or use an F-key…",
                    "修飾キー（⌘⌥⌃⇧）を追加するか、Fキーを使ってください…")
                return nil
            }
            self.pendingTriggerKind = "keyboard"
            self.pendingKeyCode = keyCode
            self.pendingModifiers = modifiers
            self.finishRecording()
            return nil
        }) {
            recordMonitors.append(monitor)
        }

        // Mouse side buttons (local = our windows, global = anywhere else)
        let mouseHandler: (NSEvent) -> Bool = { [weak self] event in
            guard let self = self, self.isRecording,
                  event.buttonNumber >= 2 else { return false }
            self.pendingTriggerKind = "mouse"
            self.pendingMouseButton = Int(event.buttonNumber)
            self.finishRecording()
            return true
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .otherMouseDown, handler: { event in
            mouseHandler(event) ? nil : event
        }) {
            recordMonitors.append(monitor)
        }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .otherMouseDown, handler: { event in
            _ = mouseHandler(event)
        }) {
            recordMonitors.append(monitor)
        }

        // Controllers (already-connected and newly connected)
        GCController.shouldMonitorBackgroundEvents = true
        for controller in GCController.controllers() {
            listenForRecording(controller)
        }
        recordControllerObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect, object: nil, queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in
                guard let self = self, self.isRecording else { return }
                self.listenForRecording(controller)
            }
        }
    }

    private func listenForRecording(_ controller: GCController) {
        for (name, button) in controller.physicalInputProfile.buttons {
            button.pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in
                    guard let self = self, self.isRecording else { return }
                    self.pendingTriggerKind = "controller"
                    self.pendingControllerButton = name
                    self.finishRecording()
                }
            }
        }
    }

    private func finishRecording() {
        stopRecordingInfrastructure()
        applyTriggerNow()
    }

    /// Persists the chosen trigger and activates it immediately.
    private func applyTriggerNow() {
        commitSettings()
        onSettingsSaved() // applyTrigger + re-localize menu
        updateTriggerLabel()
        refreshStatus()
        presetsPopup.selectItem(at: 0)
        showSaved()
    }

    private func cancelRecording() {
        stopRecordingInfrastructure()
        updateTriggerLabel()
    }

    private func stopRecordingInfrastructure() {
        isRecording = false
        changeTriggerButton.title = L10n.t("Set custom…", "カスタム…")
        for monitor in recordMonitors {
            NSEvent.removeMonitor(monitor)
        }
        recordMonitors.removeAll()
        if let observer = recordControllerObserver {
            NotificationCenter.default.removeObserver(observer)
            recordControllerObserver = nil
        }
        for controller in GCController.controllers() {
            TriggerManager.clearHandlers(of: controller)
        }
        // Reinstate the operational trigger (recording may have overwritten
        // controller handlers).
        onReapplyTrigger()
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        return modifiers
    }

    // MARK: - Actions

    @objc private func captureTapped() {
        // Hide the window first so it doesn't appear in the frozen screenshot.
        window?.orderOut(nil)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 150_000_000) // let the window vanish
            self?.onCaptureRequested()
        }
    }

    @objc private func openScreenRecordingSettings() {
        CGRequestScreenCaptureAccess()
        let url = URL(string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }

    @objc private func openDeepLSignup() {
        if let url = URL(string: "https://www.deepl.com/pro-api") {
            NSWorkspace.shared.open(url)
        }
    }
}
