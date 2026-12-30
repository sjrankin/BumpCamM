import Foundation

/// Keeps a private copy of the last opened image so it can be restored at the next launch,
/// which a sandboxed app cannot do from the original path alone.
nonisolated struct ImageCache: Sendable {
    var folder = URL.applicationSupportDirectory.appending(path: "BumpCamM")

    private var file: URL { folder.appending(path: "LastImage") }

    /// Replaces the cached image.
    func store(_ data: Data) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }

    /// The cached image data, if any.
    func load() -> Data? {
        try? Data(contentsOf: file)
    }
}
