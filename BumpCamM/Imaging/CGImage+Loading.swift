import CoreGraphics
import Foundation
import ImageIO

/// Decoding of image files.
extension CGImage {
    /// Decodes image data (any format ImageIO reads, including HEIC), applying its EXIF
    /// orientation and limiting the longer side to `maxDimension` pixels.
    @concurrent
    static func oriented(from data: Data, maxDimension: Int = 4096) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
