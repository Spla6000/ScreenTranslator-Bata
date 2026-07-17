import AppKit

/// Small borderless floating panel showing the translation near the selection.
/// Includes a "Save translation" button that records the pair in the vocabulary document.
final class TranslationPopup: NSPanel {

    private let sourceLabel = NSTextField(wrappingLabelWithString: "")
    private let translationLabel = NSTextField(wrappingLabelWithString: "")
    private let saveButton = NSButton(title: "☆ Save translation", target: nil, action: nil)
    private var dismissTimer: Timer?

    private var currentSource = ""
    private var currentTranslation = ""
    private var pinnedToSpace = false
    /// False for sessions over full-screen apps: those popups keep
    /// .canJoinAllSpaces (SessionController hides/shows them manually).
    var pinsToSpace = true

    private static let maxWidth: CGFloat = 380
    private static let padding: CGFloat = 12

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 200, height: 60),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)

        // Sit above the overlay windows (.screenSaver).
        level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        // Like the overlay: shown with .canJoinAllSpaces so it can appear over
        // full-screen apps from a background app, then pinned to its Space
        // right after first display (pinAfterFirstShow).
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true

        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 10
        background.layer?.masksToBounds = true

        sourceLabel.font = .systemFont(ofSize: 11)
        sourceLabel.textColor = .secondaryLabelColor
        translationLabel.font = .systemFont(ofSize: 14, weight: .medium)
        translationLabel.textColor = .labelColor

        saveButton.target = self
        saveButton.action = #selector(saveTapped)
        saveButton.bezelStyle = .rounded
        saveButton.controlSize = .small
        saveButton.font = .systemFont(ofSize: 11)

        let stack = NSStackView(views: [sourceLabel, translationLabel, saveButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false

        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor,
                                           constant: Self.padding),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor,
                                            constant: -Self.padding),
            stack.topAnchor.constraint(equalTo: background.topAnchor,
                                       constant: Self.padding),
            stack.bottomAnchor.constraint(equalTo: background.bottomAnchor,
                                          constant: -Self.padding)
        ])
        contentView = background
    }

    /// Shows the popup near (not covering) the selection rect (screen coordinates).
    /// - Parameter canSave: false for error messages (nothing worth saving).
    func show(sourceText: String, translation: String, near selectionRect: NSRect,
              canSave: Bool = true) {
        currentSource = sourceText
        currentTranslation = translation
        sourceLabel.stringValue = sourceText
        translationLabel.stringValue = translation
        saveButton.isHidden = !canSave
        saveButton.isEnabled = true
        saveButton.title = L10n.t("☆ Save translation", "☆ 翻訳を保存")
        layoutAndPlace(near: selectionRect)
        orderFront(nil)
        pinAfterFirstShow()
        scheduleAutoDismiss()
    }

    func showLoading(sourceText: String, near selectionRect: NSRect) {
        dismissTimer?.invalidate()
        sourceLabel.stringValue = sourceText
        translationLabel.stringValue = L10n.t("Translating…", "翻訳中…")
        saveButton.isHidden = true
        layoutAndPlace(near: selectionRect)
        orderFront(nil)
        pinAfterFirstShow()
    }

    /// Bind the popup to the Space it first appeared on (its session's Space).
    private func pinAfterFirstShow() {
        guard pinsToSpace, !pinnedToSpace else { return }
        pinnedToSpace = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            self?.collectionBehavior = [.stationary, .fullScreenAuxiliary]
        }
    }

    func dismiss() {
        dismissTimer?.invalidate()
        dismissTimer = nil
        orderOut(nil)
    }

    // MARK: - Save to vocabulary

    @objc private func saveTapped() {
        guard !currentSource.isEmpty, !currentTranslation.isEmpty else { return }
        VocabularyStore.shared.add(source: currentSource,
                                   translation: currentTranslation)
        saveButton.title = L10n.t("✓ Saved", "✓ 保存済み")
        saveButton.isEnabled = false
    }

    // MARK: - Layout

    private func layoutAndPlace(near selectionRect: NSRect) {
        // Measure required size.
        let labelWidth = Self.maxWidth - Self.padding * 2
        sourceLabel.preferredMaxLayoutWidth = labelWidth
        translationLabel.preferredMaxLayoutWidth = labelWidth
        contentView?.layoutSubtreeIfNeeded()
        let fitting = contentView?.fittingSize ?? NSSize(width: 200, height: 60)
        let size = NSSize(width: min(fitting.width, Self.maxWidth),
                          height: fitting.height)

        // Prefer below the selection; flip above if there's no room.
        let gap: CGFloat = 8
        var origin = NSPoint(x: selectionRect.midX - size.width / 2,
                             y: selectionRect.minY - size.height - gap)

        let screen = NSScreen.screens.first {
            $0.frame.intersects(selectionRect)
        } ?? NSScreen.main
        if let visible = screen?.frame {
            if origin.y < visible.minY {
                origin.y = selectionRect.maxY + gap
            }
            origin.x = max(visible.minX + 8,
                           min(origin.x, visible.maxX - size.width - 8))
        }

        setFrame(NSRect(origin: origin, size: size), display: true)
    }

    private func scheduleAutoDismiss() {
        dismissTimer?.invalidate()
        let duration = AppSettings.shared.popupAutoDismissSeconds
        guard duration > 0 else { return }
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration,
                                            repeats: false) { [weak self] _ in
            self?.dismiss()
        }
    }
}
