#if os(macOS)
import ScreenCaptureKit

/// What the user chose to capture. The filter is not changed after it is made, so it is safe to
/// hand between isolation domains.
nonisolated struct ScreenSelection: @unchecked Sendable {
    let filter: SCContentFilter
    /// The text shown in the input picker: the window or display.
    let name: String

    /// The size in pixels at which to capture the selection.
    var pixelSize: CGSize {
        filter.contentRect.size.capturePixels(scale: CGFloat(filter.pointPixelScale))
    }
}
#endif
