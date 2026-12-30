import SwiftUI

/// The settings form shown in the inspector.
struct ControlPanel: View {
    let model: AppModel

    var body: some View {
        Form {
            SourceSection(model: model)
            ShapesSection(model: model)
            ColorSection(model: model)
            LightingSection(model: model)
            ViewSection(model: model)
        }
        .formStyle(.grouped)
        #if os(macOS)
        .controlSize(.small)
        #endif
    }
}
