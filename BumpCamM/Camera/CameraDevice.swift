/// A camera that can be chosen as input.
nonisolated struct CameraDevice: Hashable, Identifiable, Sendable {
    /// The capture device's unique identifier.
    let id: String
    /// The localized camera name.
    let name: String
}
