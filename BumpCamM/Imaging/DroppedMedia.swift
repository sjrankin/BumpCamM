import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// An image or video dragged onto the window or chosen from the photo library.
nonisolated struct DroppedMedia: Transferable, Sendable {
    /// What was received.
    enum Content: Sendable {
        /// The bytes of an image file.
        case image(Data)
        /// A temporary copy of a video file, in a folder of its own.
        case video(URL)
    }

    let content: Content
    let name: String

    /// Accepts video files, image files (keeping their names) and raw image data.
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            // The received file is removed when this returns, so keep a copy.
            let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: folder,
                                                    withIntermediateDirectories: true)
            let copy = folder.appending(path: received.file.lastPathComponent)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return DroppedMedia(content: .video(copy), name: copy.lastPathComponent)
        }
        FileRepresentation(importedContentType: .image) { received in
            DroppedMedia(content: .image(try Data(contentsOf: received.file)),
                         name: received.file.lastPathComponent)
        }
        DataRepresentation(importedContentType: .image) { data in
            DroppedMedia(content: .image(data), name: "Dropped image")
        }
    }
}
