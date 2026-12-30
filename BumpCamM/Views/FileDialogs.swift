import SwiftUI

/// The open and save dialogs. A view behind a sheet cannot present, so this is attached both to
/// the main view and to the controls, and only the frontmost of the two is active.
struct FileDialogs: ViewModifier {
    let model: AppModel
    /// True where the dialogs should appear now.
    let isActive: Bool

    /// Attaches the file importer and exporter to `content`.
    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: Binding(
                get: { isActive && model.showsImporter },
                set: { model.showsImporter = $0 }
            ), allowedContentTypes: model.importTypes) { result in
                if case .success(let url) = result {
                    Task { await model.openMedia(at: url) }
                }
            }
            .fileExporter(isPresented: Binding(
                get: { isActive && model.showsExporter },
                set: { model.showsExporter = $0 }
            ), document: model.exportDocument, contentTypes: [.png, .jpeg],
                          defaultFilename: "BumpCamM") { result in
                model.finishedExport(result)
            }
    }
}
