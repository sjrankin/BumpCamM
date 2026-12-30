/// How each cell's color is treated. Raw values match `cellColor` in Metal.
nonisolated enum ColorMode: Int, CaseIterable, Codable, Identifiable, Sendable {
    case color, grayscale, posterized

    /// Stable identity for pickers.
    var id: Int { rawValue }

    /// The name shown in the controls and accepted on the command line.
    var title: String {
        switch self {
        case .color: "Color"
        case .grayscale: "Grayscale"
        case .posterized: "Posterized"
        }
    }
}
