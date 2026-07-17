import AppKit
import UniformTypeIdentifiers

/// The in-app Vocabulary Notebook: browse, search, add, edit, delete and
/// export saved translations — no external app is ever launched.
@MainActor
final class VocabularyViewController: NSViewController,
                                      NSTableViewDataSource, NSTableViewDelegate,
                                      NSSearchFieldDelegate {

    private var allEntries: [VocabularyEntry] = []
    private var filtered: [VocabularyEntry] = []

    private let searchField = NSSearchField()
    private let scrollView = NSScrollView()
    private let tableView = NSTableView()
    private let emptyLabel = NSTextField(wrappingLabelWithString: "")
    private let countLabel = NSTextField(labelWithString: "")

    private var addButton = NSButton()
    private var editButton = NSButton()
    private var deleteButton = NSButton()
    private var exportButton = NSButton()

    private enum Column {
        static let date = NSUserInterfaceItemIdentifier("date")
        static let source = NSUserInterfaceItemIdentifier("source")
        static let translation = NSUserInterfaceItemIdentifier("translation")
    }

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        buildUI()
    }

    /// Re-reads the document (call whenever this tab becomes visible).
    func reload() {
        allEntries = VocabularyStore.shared.loadEntries()
        applyFilter()
    }

    // MARK: - UI

    private func buildUI() {
        // Search + count header
        searchField.placeholderString = L10n.t("Search saved words", "保存した単語を検索")
        searchField.delegate = self
        searchField.sendsSearchStringImmediately = true
        searchField.font = .systemFont(ofSize: 13)

        addButton = Theme.filledButton(
            title: L10n.t("＋ Add", "＋ 追加"),
            fill: Theme.accent, textColor: Theme.onAccent,
            target: self, action: #selector(addTapped), minWidth: 70)

        let headerRow = NSStackView(views: [searchField, addButton])
        headerRow.orientation = .horizontal
        headerRow.spacing = 10
        searchField.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Table
        tableView.dataSource = self
        tableView.delegate = self
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.backgroundColor = .clear
        tableView.gridStyleMask = []
        tableView.rowHeight = 26
        tableView.headerView = NSTableHeaderView()
        tableView.style = .inset
        tableView.allowsMultipleSelection = false
        tableView.target = self
        tableView.doubleAction = #selector(editTapped)
        // Keep all columns within the table width; the last one fills the slack.
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle

        addColumn(Column.date, title: L10n.t("Date", "日付"), width: 96, min: 84, max: 128)
        addColumn(Column.source, title: L10n.t("Original", "原文"), width: 118, min: 80, max: 260)
        addColumn(Column.translation, title: L10n.t("Translation", "翻訳"), width: 132, min: 80, max: 400)

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let tableCard = Theme.card(scrollViewWrapper(), padding: 1)
        tableCard.translatesAutoresizingMaskIntoConstraints = false

        // Empty state
        emptyLabel.alignment = .center
        emptyLabel.font = .systemFont(ofSize: 12)
        emptyLabel.textColor = Theme.textSecondary
        emptyLabel.stringValue = L10n.t(
            "No saved words yet.\nWhen a translation appears, tap ☆ Save to add it here.",
            "保存した単語はまだありません。\n翻訳が表示されたら ☆ 保存 を押すとここに追加されます。")
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        // Footer actions
        editButton = secondaryButton(L10n.t("Edit", "編集"), #selector(editTapped))
        deleteButton = secondaryButton(L10n.t("Delete", "削除"), #selector(deleteTapped))
        exportButton = secondaryButton(L10n.t("Export…", "書き出す…"), #selector(exportTapped))
        editButton.isEnabled = false
        deleteButton.isEnabled = false

        countLabel.font = .systemFont(ofSize: 11)
        countLabel.textColor = Theme.textSecondary

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = NSStackView(views: [editButton, deleteButton, spacer, exportButton])
        footer.orientation = .horizontal
        footer.spacing = 8

        let root = NSStackView(views: [headerRow, tableCard, countLabel, footer])
        root.orientation = .vertical
        root.spacing = 10
        root.alignment = .leading
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            headerRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            tableCard.widthAnchor.constraint(equalTo: root.widthAnchor),
            footer.widthAnchor.constraint(equalTo: root.widthAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: tableCard.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableCard.centerYAnchor),
            emptyLabel.widthAnchor.constraint(lessThanOrEqualTo: tableCard.widthAnchor,
                                              constant: -40)
        ])
    }

    /// Wraps the scroll view so the card can clip it with rounded corners.
    private func scrollViewWrapper() -> NSView {
        let wrapper = NSView()
        wrapper.wantsLayer = true
        wrapper.layer?.cornerRadius = 9
        wrapper.layer?.masksToBounds = true
        wrapper.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: wrapper.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            wrapper.heightAnchor.constraint(greaterThanOrEqualToConstant: 300)
        ])
        return wrapper
    }

    private func addColumn(_ id: NSUserInterfaceItemIdentifier, title: String,
                           width: CGFloat, min: CGFloat, max: CGFloat) {
        let column = NSTableColumn(identifier: id)
        column.title = title
        column.width = width
        column.minWidth = min
        column.maxWidth = max
        tableView.addTableColumn(column)
    }

    private func secondaryButton(_ title: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .regular
        button.font = .systemFont(ofSize: 12)
        return button
    }

    // MARK: - Filtering

    private func applyFilter() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespaces).lowercased()
        if query.isEmpty {
            filtered = allEntries
        } else {
            filtered = allEntries.filter {
                $0.source.lowercased().contains(query)
                || $0.translation.lowercased().contains(query)
                || $0.date.lowercased().contains(query)
            }
        }
        tableView.reloadData()
        updateChrome()
    }

    private func updateChrome() {
        let hasAny = !allEntries.isEmpty
        emptyLabel.isHidden = hasAny
        let total = allEntries.count
        if searchField.stringValue.isEmpty {
            countLabel.stringValue = total == 0 ? "" : L10n.t("\(total) saved", "\(total) 件")
        } else {
            countLabel.stringValue = L10n.t("\(filtered.count) of \(total)",
                                            "\(total) 件中 \(filtered.count) 件")
        }
        let hasSelection = tableView.selectedRow >= 0
        editButton.isEnabled = hasSelection
        deleteButton.isEnabled = hasSelection
        exportButton.isEnabled = hasAny
    }

    func controlTextDidChange(_ obj: Notification) {
        applyFilter()
    }

    // MARK: - Table data source / delegate

    func numberOfRows(in tableView: NSTableView) -> Int { filtered.count }

    func tableView(_ tableView: NSTableView,
                   viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let id = tableColumn?.identifier, row < filtered.count else { return nil }
        let entry = filtered[row]
        let text: String
        switch id {
        case Column.date: text = entry.date
        case Column.source: text = entry.source
        default: text = entry.translation
        }

        let cellID = NSUserInterfaceItemIdentifier("cell")
        let field: NSTextField
        if let reused = tableView.makeView(withIdentifier: cellID, owner: self) as? NSTextField {
            field = reused
        } else {
            field = NSTextField(labelWithString: "")
            field.identifier = cellID
            field.lineBreakMode = .byTruncatingTail
            field.cell?.usesSingleLineMode = true
        }
        field.stringValue = text
        field.font = .systemFont(ofSize: 12,
                                 weight: id == Column.translation ? .medium : .regular)
        field.textColor = id == Column.date ? Theme.textSecondary : Theme.textPrimary
        return field
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateChrome()
    }

    /// Maps a visible (filtered) row back to its index in the full list.
    private func fullIndex(forVisibleRow row: Int) -> Int? {
        guard row >= 0, row < filtered.count else { return nil }
        let target = filtered[row].id
        return allEntries.firstIndex { $0.id == target }
    }

    // MARK: - Actions

    @objc private func addTapped() {
        presentEditor(title: L10n.t("Add a word", "単語を追加"),
                      source: "", translation: "") { [weak self] source, translation in
            guard let self = self else { return }
            let entry = VocabularyEntry(date: VocabularyStore.timestamp(),
                                        source: source, translation: translation)
            self.allEntries.append(entry)
            VocabularyStore.shared.saveAll(self.allEntries)
            self.applyFilter()
        }
    }

    @objc private func editTapped() {
        let row = tableView.selectedRow
        guard let index = fullIndex(forVisibleRow: row) else { return }
        let entry = allEntries[index]
        presentEditor(title: L10n.t("Edit word", "単語を編集"),
                      source: entry.source, translation: entry.translation) { [weak self] source, translation in
            guard let self = self else { return }
            self.allEntries[index].source = source
            self.allEntries[index].translation = translation
            VocabularyStore.shared.saveAll(self.allEntries)
            self.applyFilter()
        }
    }

    @objc private func deleteTapped() {
        let row = tableView.selectedRow
        guard let index = fullIndex(forVisibleRow: row) else { return }
        let entry = allEntries[index]

        let alert = NSAlert()
        alert.messageText = L10n.t("Delete this word?", "この単語を削除しますか？")
        alert.informativeText = "\(entry.source) → \(entry.translation)"
        alert.addButton(withTitle: L10n.t("Delete", "削除"))
        alert.addButton(withTitle: L10n.t("Cancel", "キャンセル"))
        alert.alertStyle = .warning
        guard let window = view.window else { return }
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self = self else { return }
            self.allEntries.remove(at: index)
            VocabularyStore.shared.saveAll(self.allEntries)
            self.applyFilter()
        }
    }

    @objc private func exportTapped() {
        let panel = NSSavePanel()
        panel.title = L10n.t("Export Vocabulary", "単語帳を書き出す")
        panel.nameFieldStringValue = "Vocabulary.md"
        panel.allowedContentTypes = [.init(filenameExtension: "md") ?? .plainText]
        guard let window = view.window else { return }
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let destination = panel.url else { return }
            let source = VocabularyStore.shared.documentURL
            try? FileManager.default.removeItem(at: destination)
            try? FileManager.default.copyItem(at: source, to: destination)
        }
    }

    // MARK: - Add / edit sheet

    private func presentEditor(title: String, source: String, translation: String,
                               onSave: @escaping (String, String) -> Void) {
        guard let window = view.window else { return }

        let sourceField = NSTextField(string: source)
        let translationField = NSTextField(string: translation)
        sourceField.placeholderString = L10n.t("Original text", "原文")
        translationField.placeholderString = L10n.t("Translation", "翻訳")
        for field in [sourceField, translationField] {
            field.font = .systemFont(ofSize: 13)
            field.translatesAutoresizingMaskIntoConstraints = false
            field.widthAnchor.constraint(equalToConstant: 300).isActive = true
        }
        let sourceCaption = captionLabel(L10n.t("Original", "原文"))
        let translationCaption = captionLabel(L10n.t("Translation", "翻訳"))

        let stack = NSStackView(views: [
            sourceCaption, sourceField, translationCaption, translationField
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.setCustomSpacing(12, after: sourceField)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 108))
        accessory.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: accessory.topAnchor),
            stack.bottomAnchor.constraint(equalTo: accessory.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: accessory.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: accessory.trailingAnchor)
        ])

        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: L10n.t("Save", "保存"))
        alert.addButton(withTitle: L10n.t("Cancel", "キャンセル"))
        alert.accessoryView = accessory
        alert.window.initialFirstResponder = sourceField

        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            let src = sourceField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let trs = translationField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !src.isEmpty || !trs.isEmpty else { return }
            onSave(src, trs)
        }
    }

    private func captionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = Theme.textSecondary
        return label
    }
}
