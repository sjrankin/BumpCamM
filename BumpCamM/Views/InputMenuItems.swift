import SwiftUI

/// The contents of the input menu: the available sources, followed by commands that load more.
struct InputMenuItems: View {
    let model: AppModel
    /// Opens the photo library, where there is a command for it.
    let choosePhoto: (() -> Void)?

    var body: some View {
        Picker("Input", selection: Binding(
            get: { model.selectedSourceID },
            set: { id in Task { await model.select(sourceID: id) } }
        )) {
            ForEach(model.sources) { source in
                Text(source.title).tag(source.id)
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
        Divider()
        Button("Load Image…", systemImage: "photo") {
            model.chooseFile(of: [.image])
        }
        Button("Load Video…", systemImage: "film") {
            model.chooseFile(of: [.movie])
        }
        #if os(macOS)
        Button("Screen Capture…", systemImage: "macwindow.on.rectangle",
               action: model.chooseScreen)
        #endif
        if let choosePhoto {
            Button("Choose from Photos…", systemImage: "photo.on.rectangle",
                   action: choosePhoto)
        }
    }
}
