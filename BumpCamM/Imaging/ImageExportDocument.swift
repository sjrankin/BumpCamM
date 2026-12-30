import SwiftUI
import UniformTypeIdentifiers

/// A rendered picture being saved through the system file exporter.
nonisolated struct ImageExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.png, .jpeg]

    let image: CGImage

    /// Wraps a rendered image.
    init(image: CGImage) {
        self.image = image
    }

    /// Reading is not supported; this document is only written.
    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    /// Encodes the image in the format chosen in the save panel.
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let data = image.encoded(as: configuration.contentType) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return FileWrapper(regularFileWithContents: data)
    }
}
