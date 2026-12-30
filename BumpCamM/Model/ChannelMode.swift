/// A color channel that can set each cell's height or size.
/// Raw values match `selectedValue` in Metal and are saved in the settings.
nonisolated enum ChannelMode: Int, CaseIterable, Codable, Identifiable, Sendable {
    case none, brightness, red, green, blue, saturation, colorfulness, hue

    /// The order in which the size choices are listed.
    static let sizeChoices: [ChannelMode] = [
        .none, .brightness, .hue, .saturation, .colorfulness, .red, .green, .blue
    ]

    /// Stable identity for pickers.
    var id: Int { rawValue }

    /// The name shown in the controls and accepted on the command line.
    var title: String {
        switch self {
        case .none: "None"
        case .brightness: "Brightness"
        case .red: "Red"
        case .green: "Green"
        case .blue: "Blue"
        case .saturation: "Saturation"
        case .colorfulness: "Colorfulness"
        case .hue: "Hue"
        }
    }
}
