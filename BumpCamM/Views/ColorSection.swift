import SwiftUI

/// Color treatment and background color.
struct ColorSection: View {
    @Bindable var model: AppModel
    @Environment(\.self) private var environment

    var body: some View {
        Section("Color") {
            Group {
                Picker("Mode", selection: $model.settings.colorMode) {
                    ForEach(ColorMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                SliderRow(title: "Levels", value: $model.settings.levels, range: 2...16, step: 1)
            }
            .disabled(!model.hasScene)
            ColorPicker("Background", selection: Binding(
                get: {
                    let color = model.settings.background
                    return Color(.sRGB, red: color.red, green: color.green, blue: color.blue)
                },
                set: { newColor in
                    let resolved = newColor.resolve(in: environment)
                    model.settings.background = BackgroundColor(
                        red: Double(resolved.red), green: Double(resolved.green),
                        blue: Double(resolved.blue))
                }
            ), supportsOpacity: false)
        }
    }
}
