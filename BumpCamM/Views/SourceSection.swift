import PhotosUI
import SwiftUI

/// Input selection and loading, flipping, and saving images.
struct SourceSection: View {
    @Bindable var model: AppModel

    var body: some View {
        Section("Source") {
            InputMenu(model: model)
            if let message = model.cameraWarning {
                WarningRow(message: message)
            }
            if let message = model.notice {
                WarningRow(message: message) {
                    model.dismissNotice()
                }
            }
            #if os(macOS)
            if model.isCapturingScreen {
                ScreenCaptureControls(model: model)
            }
            #endif
            Toggle("Mirror camera", isOn: $model.settings.mirror)
            Toggle("Flip vertical", isOn: $model.settings.flipVertical)
            SaveImageButton(model: model)
        }
    }
}
