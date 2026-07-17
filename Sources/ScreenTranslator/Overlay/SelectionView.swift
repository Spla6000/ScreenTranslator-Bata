import AppKit

/// Draws the frozen screenshot and fakes text selection: invisible hit-zones over
/// each OCR WordBox. Click selects one word; click-drag selects every word whose
/// box intersects the drag rectangle, joined in reading order.
final class SelectionView: NSView {

    // Flipped so the view's origin is TOP-LEFT, matching WordBox image coordinates.
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    private let scaleFactor: CGFloat

    /// Wired up by SessionController after the window is created
    /// (each overlay session routes to its own popup/translation task).
    var onSelection: ((String, NSRect) -> Void)?
    var onDismiss: (() -> Void)?

    /// WordBoxes in image PIXEL coordinates (top-left origin). Set after async OCR.
    var wordBoxes: [WordBox] = [] {
        didSet { needsDisplay = true }
    }

    private var selectedIndices: Set<Int> = []
    private var hoveredIndex: Int?
    private var dragStart: NSPoint?
    private var dragRect: NSRect?
    private var isDragging = false

    init(frame: NSRect, scaleFactor: CGFloat) {
        self.scaleFactor = scaleFactor
        super.init(frame: frame)
    }

    /// First click on the overlay must select immediately, even when the app
    /// isn't active (sessions no longer activate the app — that caused macOS
    /// to switch to a Space that already had our windows).
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Coordinate conversion (image pixels -> view points)

    private func viewRect(for box: WordBox) -> NSRect {
        NSRect(x: box.x / scaleFactor,
               y: box.y / scaleFactor,
               width: box.width / scaleFactor,
               height: box.height / scaleFactor)
    }

    // MARK: - Drawing

    private static let pauseBarHeight: CGFloat = 30

    // This view is a TRANSPARENT layer above the screenshot background —
    // it draws only the pause bar, highlights, and drag rectangle. The
    // screenshot itself is rendered pixel-exact by the background layer.
    override func draw(_ dirtyRect: NSRect) {
        drawPauseBar()

        // Hover highlight
        if let hoveredIndex = hoveredIndex, hoveredIndex < wordBoxes.count,
           !selectedIndices.contains(hoveredIndex) {
            NSColor.systemYellow.withAlphaComponent(0.25).setFill()
            viewRect(for: wordBoxes[hoveredIndex]).insetBy(dx: -2, dy: -2).fill()
        }

        // Selection highlight
        NSColor.systemBlue.withAlphaComponent(0.35).setFill()
        for index in selectedIndices where index < wordBoxes.count {
            viewRect(for: wordBoxes[index]).insetBy(dx: -2, dy: -2).fill()
        }

        // Drag rectangle
        if let dragRect = dragRect {
            NSColor.systemBlue.withAlphaComponent(0.12).setFill()
            dragRect.fill()
            NSColor.systemBlue.withAlphaComponent(0.6).setStroke()
            let path = NSBezierPath(rect: dragRect)
            path.lineWidth = 1
            path.stroke()
        }
    }

    /// Green bar along the bottom edge: tells the user the screen is paused
    /// and translation mode is active.
    private func drawPauseBar() {
        // View is flipped, so the bottom of the screen is at y = bounds.height.
        let barRect = NSRect(x: 0,
                             y: bounds.height - Self.pauseBarHeight,
                             width: bounds.width,
                             height: Self.pauseBarHeight)
        NSColor.systemGreen.withAlphaComponent(0.9).setFill()
        barRect.fill()

        let message = wordBoxes.isEmpty
            ? L10n.t("⏸ Screen paused — reading text…",
                     "⏸ 画面を一時停止中 — テキストを読み取り中…")
            : L10n.t("⏸ Screen paused — click or drag over text to translate · trigger or Esc to exit",
                     "⏸ 画面を一時停止中 — テキストをクリック／ドラッグで翻訳 · トリガーまたは Esc で終了")
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let size = message.size(withAttributes: attributes)
        let point = NSPoint(x: barRect.midX - size.width / 2,
                            y: barRect.midY - size.height / 2)
        message.draw(at: point, withAttributes: attributes)
    }

    // MARK: - Cursor & hover

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways],
            owner: self,
            userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let newHover = wordBoxes.firstIndex { viewRect(for: $0).contains(point) }
        if newHover != hoveredIndex {
            hoveredIndex = newHover
            needsDisplay = true
        }
    }

    // MARK: - Selection

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        dragStart = point
        dragRect = nil
        isDragging = false
        selectedIndices.removeAll()
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart else { return }
        let point = convert(event.locationInWindow, from: nil)
        isDragging = true
        let rect = NSRect(x: min(start.x, point.x),
                          y: min(start.y, point.y),
                          width: abs(point.x - start.x),
                          height: abs(point.y - start.y))
        dragRect = rect
        selectedIndices = Set(wordBoxes.indices.filter {
            viewRect(for: wordBoxes[$0]).intersects(rect)
        })
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            dragStart = nil
            dragRect = nil
            needsDisplay = true
        }

        if !isDragging {
            // Plain click: select the single word under the cursor (if any).
            let point = convert(event.locationInWindow, from: nil)
            if let index = wordBoxes.firstIndex(where: { viewRect(for: $0).contains(point) }) {
                selectedIndices = [index]
            } else {
                // Clicked empty space: clear selection / dismiss popup.
                selectedIndices.removeAll()
                onSelection?("", .zero)
                return
            }
        }

        guard !selectedIndices.isEmpty else { return }

        // Join in reading order: by lineIndex, then wordIndex.
        let boxes = selectedIndices.map { wordBoxes[$0] }
            .sorted { ($0.lineIndex, $0.wordIndex) < ($1.lineIndex, $1.wordIndex) }
        let separator = AppSettings.shared.usesCJKJoining ? "" : " "
        let text = boxes.map(\.text).joined(separator: separator)

        // Union of selected boxes in SCREEN coordinates, for popup placement.
        var union = viewRect(for: boxes[0])
        for box in boxes.dropFirst() {
            union = union.union(viewRect(for: box))
        }
        let windowRect = convert(union, to: nil)
        let screenRect = window?.convertToScreen(windowRect) ?? .zero

        onSelection?(text, screenRect)
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            onDismiss?()
        } else {
            super.keyDown(with: event)
        }
    }
}
