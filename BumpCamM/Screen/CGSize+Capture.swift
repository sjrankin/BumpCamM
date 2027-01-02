import CoreGraphics

extension CGSize {
    /// The longest side, in pixels, of a captured frame. Larger content is scaled down.
    nonisolated static let captureLimit: CGFloat = 2560

    /// The pixel size to capture content of this size in points, at `scale` pixels per point.
    /// The shape is kept, the longer side is limited, and each side is an even whole number.
    nonisolated func capturePixels(scale: CGFloat, limit: CGFloat = captureLimit) -> CGSize {
        let pixels = CGSize(width: width * scale, height: height * scale)
        let longest = max(pixels.width, pixels.height)
        let fit = longest > limit ? limit / longest : 1
        func even(_ length: CGFloat) -> CGFloat {
            max(2, (length * fit / 2).rounded() * 2)
        }
        return CGSize(width: even(pixels.width), height: even(pixels.height))
    }

    /// True if either side differs from `other` by more than rounding can explain.
    nonisolated func differsForCapture(from other: CGSize) -> Bool {
        abs(width - other.width) > 4 || abs(height - other.height) > 4
    }
}
