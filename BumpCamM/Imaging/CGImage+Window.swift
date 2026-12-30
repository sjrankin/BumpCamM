#if os(macOS)
import AppKit
import ScreenCaptureKit

/// Window capture for testing.
extension CGImage {
    /// A picture of this app's main window, controls included, for the `--shot-ui` test option.
    /// Capturing the app's own windows needs no screen recording permission.
    @MainActor
    static func ofMainWindow() async -> CGImage? {
        guard let window = NSApplication.shared.windows.first(where: \.isVisible),
              let content = try? await SCShareableContent.currentProcess,
              let target = content.windows.first(where: {
                  $0.windowID == CGWindowID(window.windowNumber)
              }) else { return nil }
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let configuration = SCStreamConfiguration()
        configuration.width = Int(window.frame.width * window.backingScaleFactor)
        configuration.height = Int(window.frame.height * window.backingScaleFactor)
        configuration.showsCursor = false
        return try? await SCScreenshotManager.captureImage(contentFilter: filter,
                                                           configuration: configuration)
    }
}
#endif
