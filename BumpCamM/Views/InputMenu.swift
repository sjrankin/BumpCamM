import PhotosUI
import SwiftUI

/// The "Input" control: the available sources, followed by commands that load more.
struct InputMenu: View {
    let model: AppModel
    #if os(iOS)
    @State private var showsPhotos = false
    @State private var photo: PhotosPickerItem?
    #endif

    /// The name of the source being shown.
    private var selectedTitle: String {
        model.sources.first { $0.id == model.selectedSourceID }?.title ?? ""
    }

    var body: some View {
        Group {
            #if os(macOS)
            LabeledContent("Input") {
                Menu(selectedTitle) {
                    InputMenuItems(model: model, choosePhoto: nil)
                }
            }
            #else
            // The whole row opens the menu, as with a picker.
            Menu {
                InputMenuItems(model: model) {
                    showsPhotos = true
                }
            } label: {
                LabeledContent {
                    HStack {
                        Text(selectedTitle)
                        Image(systemName: "chevron.up.chevron.down")
                            .imageScale(.small)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(.secondary)
                } label: {
                    Text("Input")
                }
            }
            // A menu would otherwise draw its row in the accent color.
            .tint(.primary)
            #endif
        }
        #if os(iOS)
        .photosPicker(isPresented: $showsPhotos, selection: $photo,
                      matching: .any(of: [.images, .videos]))
        .onChange(of: photo) {
            guard let photo else { return }
            Task {
                if let item = try? await photo.loadTransferable(type: DroppedMedia.self) {
                    await model.open(item)
                }
                self.photo = nil
            }
        }
        #endif
    }
}
