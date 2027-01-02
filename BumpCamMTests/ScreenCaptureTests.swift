#if os(macOS)
import AppKit
import ScreenCaptureKit
import Testing
@testable import BumpCamM

/// Captures a window of the test's own, which needs no screen recording permission.
@MainActor
struct ScreenCaptureTests {
    /// Waits for a frame of the given width, returning its size and the color of its middle.
    private func frame(from capture: ScreenCapture, width: Int) async throws
        -> (height: Int, blue: UInt8, green: UInt8, red: UInt8)? {
        for _ in 0..<100 {
            try await Task.sleep(for: .milliseconds(50))
            guard let buffer = capture.mailbox.take()?.pixelBuffer,
                  abs(CVPixelBufferGetWidth(buffer) - width) <= 4 else { continue }
            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
            let base = try #require(CVPixelBufferGetBaseAddress(buffer))
            let height = CVPixelBufferGetHeight(buffer)
            let offset = height / 2 * CVPixelBufferGetBytesPerRow(buffer)
                + CVPixelBufferGetWidth(buffer) / 2 * 4
            let bytes = base.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
            return (height, bytes[0], bytes[1], bytes[2])
        }
        return nil
    }

    /// Frames arrive with the window's picture, and follow it when it is resized.
    @Test func streamsAWindowAndFollowsItsSize() async throws {
        let window = NSWindow(contentRect: CGRect(x: 200, y: 200, width: 320, height: 200),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
        window.orderFrontRegardless()
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(500))

        let content = try await SCShareableContent.currentProcess
        let shared = try #require(
            content.windows.first { $0.windowID == CGWindowID(window.windowNumber) })
        let filter = SCContentFilter(desktopIndependentWindow: shared)
        let scale = CGFloat(filter.pointPixelScale)
        let capture = ScreenCapture()
        try await capture.start(filter: filter, pixelSize: ScreenSelection(filter: filter, name: "Test").pixelSize,
                                showsPointer: false)

        let first = try #require(try await frame(from: capture, width: Int(320 * scale)))
        #expect(abs(first.height - Int(200 * scale)) <= 4)
        #expect(first.green > 200 && first.red < 60 && first.blue < 60)

        window.setContentSize(CGSize(width: 480, height: 240))
        window.backgroundColor = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        let second = try #require(try await frame(from: capture, width: Int(480 * scale)))
        #expect(abs(second.height - Int(240 * scale)) <= 4)
        #expect(second.red > 200 && second.green < 60)

        await capture.stop()
        #expect(capture.mailbox.take() == nil)
    }
}
#endif
