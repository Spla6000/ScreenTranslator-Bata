import Foundation

/// One OCR-recognized word with pixel coordinates on its display's screenshot.
/// Origin is TOP-LEFT of the screenshot image (Vision's bottom-left origin is
/// flipped when WordBoxes are built in OCRService).
struct WordBox {
    let text: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let lineIndex: Int
    let wordIndex: Int

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}
