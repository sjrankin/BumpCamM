import Synchronization

/// Holds only the newest camera frame, so the renderer never falls behind the camera.
nonisolated final class FrameMailbox: Sendable {
    private let frame = Mutex<CameraFrame?>(nil)

    /// Replaces any unread frame.
    func post(_ newFrame: CameraFrame) {
        frame.withLock { $0 = newFrame }
    }

    /// Removes and returns the newest frame, or nil if none arrived since the last call.
    func take() -> CameraFrame? {
        frame.withLock { stored in
            defer { stored = nil }
            return stored
        }
    }
}
