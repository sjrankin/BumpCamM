import SwiftUI

/// Material, light and shadow settings.
struct LightingSection: View {
    @Bindable var model: AppModel

    var body: some View {
        Section("Lighting") {
            Picker("Material", selection: $model.settings.finish) {
                ForEach(SurfaceFinish.allCases) { finish in
                    Text(finish.rawValue).tag(finish)
                }
            }
            SliderRow(title: "Light", value: $model.settings.light, range: 0...3, step: 0.05)
            SliderRow(title: "Metallic", value: $model.settings.metallic,
                      range: 0...1, step: 0.01)
            SliderRow(title: "Roughness", value: $model.settings.roughness,
                      range: 0.05...1, step: 0.01)
            Toggle("Shadows", isOn: $model.settings.shadows)
        }
        .disabled(!model.hasScene)
    }
}
