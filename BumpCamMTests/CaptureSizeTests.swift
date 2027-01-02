import CoreGraphics
import Testing
@testable import BumpCamM

/// Tests of the size at which content is captured.
struct CaptureSizeTests {
    /// Points become pixels at the display's scale.
    @Test func scalesToPixels() {
        let size = CGSize(width: 640, height: 400).capturePixels(scale: 2)
        #expect(size == CGSize(width: 1280, height: 800))
    }

    /// Large content keeps its shape within the limit.
    @Test func limitsTheLongerSide() {
        let size = CGSize(width: 3000, height: 1500).capturePixels(scale: 2)
        #expect(size == CGSize(width: 2560, height: 1280))
    }

    /// Sides are even and never zero.
    @Test func roundsToEvenSides() {
        #expect(CGSize(width: 101, height: 0).capturePixels(scale: 1)
                == CGSize(width: 102, height: 2))
    }

    /// Rounding differences do not count as a new size.
    @Test func ignoresRounding() {
        let size = CGSize(width: 800, height: 600)
        #expect(!size.differsForCapture(from: CGSize(width: 802, height: 598)))
        #expect(size.differsForCapture(from: CGSize(width: 800, height: 500)))
    }
}
