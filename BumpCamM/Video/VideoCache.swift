import Foundation

/// Keeps a private copy of the last opened video so it can be restored at the next launch.
/// The copy keeps the file extension, which AVFoundation needs to recognize the format.
nonisolated struct VideoCache: Sendable {
    var folder = URL.applicationSupportDirectory.appending(path: "BumpCamM")

    private static let prefix = "LastVideo."

    /// The cached video, if any.
    func url() -> URL? {
        let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)
        return files?.first { $0.lastPathComponent.hasPrefix(Self.prefix) }
    }

    /// Replaces the cached video with a copy of `source` and returns the copy.
    /// The previous video is kept if the copy fails.
    @concurrent
    func store(_ source: URL) async throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let incoming = folder.appending(path: "IncomingVideo")
        try? files.removeItem(at: incoming)
        try files.copyItem(at: source, to: incoming)
        while let old = url() {
            try files.removeItem(at: old)
        }
        let copy = folder.appending(path: Self.prefix + source.pathExtension)
        try files.moveItem(at: incoming, to: copy)
        return copy
    }
}
