import AppKit
import ScreenCaptureKit

struct DisplayCapture {
    let screen: NSScreen
    let image: CGImage
    let scaleFactor: CGFloat
}

enum CaptureError: Error, LocalizedError {
    case noDisplays
    case captureFailed

    var errorDescription: String? {
        switch self {
        case .noDisplays: return "No display found to capture."
        case .captureFailed: return "Screen capture failed. Check Screen Recording permission."
        }
    }
}

/// Captures a screenshot of ONE display (the one the user activated the app on),
/// accounting for its Retina scale factor.
final class ScreenCaptureService {

    func capture(screen: NSScreen) async throws -> DisplayCapture {
        guard let displayID = Self.displayID(of: screen) else {
            throw CaptureError.captureFailed
        }
        let scale = screen.backingScaleFactor

        if #available(macOS 14.0, *) {
            // Preferred path: ScreenCaptureKit's SCScreenshotManager.
            let content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                throw CaptureError.captureFailed
            }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            config.width = Int(CGFloat(display.width) * scale)
            config.height = Int(CGFloat(display.height) * scale)
            config.showsCursor = false
            config.captureResolution = .best // full native resolution, no downsampling
            let image = try await SCScreenshotManager.captureImage(
                contentFilter: filter, configuration: config)
            return DisplayCapture(screen: screen, image: image, scaleFactor: scale)
        } else {
            // macOS 13 fallback: SCScreenshotManager is unavailable before macOS 14,
            // so use CGDisplayCreateImage (deprecated in 14, still functional).
            guard let image = CGDisplayCreateImage(displayID) else {
                throw CaptureError.captureFailed
            }
            return DisplayCapture(screen: screen, image: image, scaleFactor: scale)
        }
    }

    // MARK: - NSScreen -> CGDirectDisplayID mapping

    private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        guard let number = screen.deviceDescription[
            NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
        return CGDirectDisplayID(truncating: number)
    }
}
