import SwiftUI

/// Camera commands and a reminder of the gestures.
struct ViewSection: View {
    let model: AppModel

    var body: some View {
        Section {
            Group {
                Button("Reset View", systemImage: "arrow.counterclockwise",
                       action: model.resetView)
                Button("Tour", systemImage: "airplane", action: model.startTour)
            }
            .disabled(!model.hasScene)
        } header: {
            Text("View")
        } footer: {
            #if os(macOS)
            Text("""
                Drag: rotate. Command-drag: move the image.
                Wheel or pinch: zoom. Double-click: reset.
                Drop an image on the window.
                """)
            #else
            Text("""
                Drag: rotate. Two-finger drag: move the image.
                Pinch: zoom. Double-tap: reset.
                Drop an image on the view.
                """)
            #endif
        }
    }
}
