#if os(macOS)
import SwiftUI

/// Controls shown while the input is a screen capture.
struct ScreenCaptureControls: View {
    @Bindable var model: AppModel

    var body: some View {
        Toggle("Show pointer", isOn: $model.settings.showsPointer)
        HStack {
            Button("Change Capture…", systemImage: "macwindow.on.rectangle",
                   action: model.chooseScreen)
            Button("Stop Capture", systemImage: "stop.circle") {
                Task { await model.stopScreenCapture() }
            }
        }
    }
}
#endif
