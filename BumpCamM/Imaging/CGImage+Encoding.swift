import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Encoding for saving.
extension CGImage {
    /// Encodes the image as PNG, or as JPEG at 92% quality.
    nonisolated func encoded(as type: UTType) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, type.identifier as CFString, 1, nil
        ) else { return nil }
        let options = [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary
        CGImageDestinationAddImage(destination, self, options)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
