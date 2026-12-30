import SwiftUI

/// Renders the 3D view and presents the file exporter.
struct SaveImageButton: View {
    let model: AppModel

    var body: some View {
        Button("Save Image…", systemImage: "square.and.arrow.down") {
            Task { await model.saveImage() }
        }
    }
}
