import AppKit

/// One saved word/sentence pair.
struct VocabularyEntry: Identifiable, Equatable {
    let id: UUID
    var date: String
    var source: String
    var translation: String

    init(id: UUID = UUID(), date: String, source: String, translation: String) {
        self.id = id
        self.date = date
        self.source = source
        self.translation = translation
    }
}

/// Saves translated words/sentences to an in-app vocabulary document:
/// ~/Library/Application Support/ScreenTranslator/Vocabulary.md
/// (a Markdown table with date, original text, and translation).
///
/// The Markdown file remains the single source of truth so users can still
/// open/export it, but the app reads and rewrites it to support browsing,
/// editing and deleting entries inside the app.
final class VocabularyStore {

    static let shared = VocabularyStore()

    private var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory,
                                 in: .userDomainMask)[0]
            .appendingPathComponent("ScreenTranslator", isDirectory: true)
    }

    private var fileURL: URL {
        directory.appendingPathComponent("Vocabulary.md")
    }

    /// The document location (for export / reveal in Finder).
    var documentURL: URL { fileURL }

    private static let header = """
    # ScreenTranslator Vocabulary

    | Date | Original | Translation |
    |---|---|---|

    """

    // MARK: - Read

    /// All saved entries, newest last (file order). Fresh UUIDs each load.
    func loadEntries() -> [VocabularyEntry] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else {
            return []
        }
        var result: [VocabularyEntry] = []
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("|") else { continue }
            if line.contains("---") { continue }              // separator row
            guard let cells = parseRow(line), cells.count == 3 else { continue }
            // Skip the header row.
            if cells[0].caseInsensitiveCompare("Date") == .orderedSame,
               cells[1].caseInsensitiveCompare("Original") == .orderedSame {
                continue
            }
            result.append(VocabularyEntry(date: cells[0],
                                          source: cells[1],
                                          translation: cells[2]))
        }
        return result
    }

    // MARK: - Write

    /// Appends one entry (original + translation) to the document.
    /// Used by the translation popup's "Save" button.
    func add(source: String, translation: String) {
        let entry = VocabularyEntry(date: Self.timestamp(),
                                    source: source,
                                    translation: translation)
        var entries = loadEntries()
        entries.append(entry)
        saveAll(entries)
    }

    /// Rewrites the whole document from the given entries (edit / delete / reorder).
    func saveAll(_ entries: [VocabularyEntry]) {
        ensureDirectory()
        var text = Self.header
        for entry in entries {
            text += "| \(escape(entry.date)) | \(escape(entry.source)) | "
                  + "\(escape(entry.translation)) |\n"
        }
        do {
            try text.data(using: .utf8)?.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("ScreenTranslator: failed to save vocabulary: \(error)")
        }
    }

    /// A fresh "yyyy-MM-dd HH:mm" timestamp (used for new manual entries too).
    static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: Date())
    }

    // MARK: - Export / reveal

    /// Opens the vocabulary document in the default Markdown app.
    func openDocument() {
        ensureFileExists()
        NSWorkspace.shared.open(fileURL)
    }

    /// Reveals the document in Finder.
    func revealInFinder() {
        ensureFileExists()
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
    }

    // MARK: - Helpers

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: directory,
                                                 withIntermediateDirectories: true)
    }

    private func ensureFileExists() {
        guard !FileManager.default.fileExists(atPath: fileURL.path) else { return }
        ensureDirectory()
        try? Self.header.data(using: .utf8)?.write(to: fileURL)
    }

    /// Keep the Markdown table intact: no bare pipes or newlines inside cells.
    private func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: " ")
    }

    /// Splits a "| a | b | c |" row into cells, honoring escaped "\|".
    private func parseRow(_ row: String) -> [String]? {
        let placeholder = "\u{0001}"
        let safe = row.replacingOccurrences(of: "\\|", with: placeholder)
        var parts = safe.components(separatedBy: "|")
        if parts.first?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            parts.removeFirst()
        }
        if parts.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            parts.removeLast()
        }
        guard !parts.isEmpty else { return nil }
        return parts.map {
            $0.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: placeholder, with: "|")
        }
    }
}
