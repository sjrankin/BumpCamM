import Foundation

/// An opaque sRGB color that can be saved with the settings.
nonisolated struct BackgroundColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    /// The default background.
    static let black = BackgroundColor(red: 0, green: 0, blue: 0)

    /// The color in linear light, as the renderer needs it.
    var linear: SIMD3<Float> {
        /// Applies the sRGB transfer function to one channel.
        func decode(_ value: Double) -> Float {
            Float(value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4))
        }
        return SIMD3(decode(red), decode(green), decode(blue))
    }
}

