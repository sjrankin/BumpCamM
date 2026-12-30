import CoreVideo

/// One BGRA video frame. The pixel buffer is only read after capture, so it is safe to hand
/// between isolation domains.
nonisolated struct CameraFrame: @unchecked Sendable {
    let pixelBuffer: CVPixelBuffer
}
