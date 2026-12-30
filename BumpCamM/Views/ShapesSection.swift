import SwiftUI

/// Shape, grid density and height settings.
struct ShapesSection: View {
    @Bindable var model: AppModel

    var body: some View {
        Section {
            Picker("Shape", selection: $model.settings.shape) {
                ForEach(ShapeKind.allCases) { shape in
                    Text(shape.rawValue).tag(shape)
                }
            }
            Group {
                Picker("Columns", selection: $model.settings.columns) {
                    ForEach(AppSettings.columnChoices, id: \.self) { count in
                        Text(count, format: .number).tag(count)
                    }
                }
                SliderRow(title: "Shape size", value: $model.settings.shapeSize,
                          range: 0.2...1.2, step: 0.01)
                    .disabled(needsSizeMode)
                Picker("Size from", selection: $model.settings.sizeMode) {
                    ForEach(ChannelMode.sizeChoices) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Picker("Size mode", selection: $model.settings.sizeDirection) {
                    ForEach(SizeDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(model.settings.sizeMode == .none)
                Picker("Height from", selection: $model.settings.heightMode) {
                    ForEach(ChannelMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Toggle("Invert height", isOn: $model.settings.heightInvert)
                SliderRow(title: "Height", value: $model.settings.heightAmount,
                          range: 0...6, step: 0.05)
            }
            .disabled(!model.hasScene)
        } header: {
            Text("Shapes")
        } footer: {
            if !model.hasScene {
                Text("""
                    "None" shows the picture unaltered, so shape, color and light do not \
                    apply.
                    """)
            } else if needsSizeMode {
                Text("Choose \"Size from\" to mark the wireframe's nodes with sized dots.")
            }
        }
    }

    /// True for a wireframe without node dots, where there is nothing for "Shape size" to size.
    private var needsSizeMode: Bool {
        model.settings.shape.isWireframe && model.settings.sizeMode == .none
    }
}
