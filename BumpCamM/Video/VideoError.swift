/// Why a video could not be opened.
nonisolated enum VideoError: Error {
    /// The file has no video track.
    case noVideo
}
