/// Reasons the Metal renderer can fail.
nonisolated enum RendererError: Error {
    case noDevice
    case resourceCreationFailed
}
