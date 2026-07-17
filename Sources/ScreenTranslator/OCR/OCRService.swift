import Foundation
@preconcurrency import Vision

/// Wraps the Vision framework. Runs VNRecognizeTextRequest on a screenshot and
/// returns per-word boxes in image pixel coordinates (top-left origin).
final class OCRService {

    /// - Parameters:
    ///   - image: the captured screenshot (pixels).
    ///   - languages: Vision recognition language codes, e.g. ["ja-JP"].
    func recognizeWords(in image: CGImage, languages: [String]) async throws -> [WordBox] {
        try await withCheckedThrowingContinuation { continuation in
            // Everything Vision-related is created and used inside this one
            // background closure, so no non-Sendable object crosses threads.
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }
                    let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                    let words = Self.wordBoxes(from: observations,
                                               imageWidth: image.width,
                                               imageHeight: image.height)
                    continuation.resume(returning: words)
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                if !languages.isEmpty {
                    request.recognitionLanguages = languages
                }

                let handler = VNImageRequestHandler(cgImage: image, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Vision returns text per LINE (VNRecognizedTextObservation), not per word.
    /// Individual word boxes are derived with boundingBox(for:) on substring ranges.
    /// Vision's normalized boxes have a BOTTOM-LEFT origin; we flip the y-axis here
    /// so all downstream code works with top-left-origin pixel coordinates.
    private static func wordBoxes(from observations: [VNRecognizedTextObservation],
                                  imageWidth: Int,
                                  imageHeight: Int) -> [WordBox] {
        let w = Double(imageWidth)
        let h = Double(imageHeight)

        // Sort lines into reading order: top to bottom, then left to right.
        let sorted = observations.sorted { a, b in
            let ay = 1.0 - Double(a.boundingBox.maxY)
            let by = 1.0 - Double(b.boundingBox.maxY)
            if abs(ay - by) > 0.01 { return ay < by }
            return a.boundingBox.minX < b.boundingBox.minX
        }

        var result: [WordBox] = []
        for (lineIndex, observation) in sorted.enumerated() {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let text = candidate.string
            var wordIndex = 0
            text.enumerateSubstrings(in: text.startIndex..<text.endIndex,
                                     options: .byWords) { substring, range, _, _ in
                guard let substring = substring, !substring.isEmpty else { return }
                guard let boxObservation = try? candidate.boundingBox(for: range) else { return }
                let box = boxObservation.boundingBox // normalized, bottom-left origin
                let wordBox = WordBox(
                    text: substring,
                    x: Double(box.minX) * w,
                    y: (1.0 - Double(box.maxY)) * h, // y-axis flip
                    width: Double(box.width) * w,
                    height: Double(box.height) * h,
                    lineIndex: lineIndex,
                    wordIndex: wordIndex
                )
                result.append(wordBox)
                wordIndex += 1
            }
        }
        return result
    }
}
