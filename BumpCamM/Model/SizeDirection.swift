/// Which way "Size from" changes a shape's size. Raw values match `sizeScale` in Metal and are
/// saved in the settings.
nonisolated enum SizeDirection: Int, CaseIterable, Codable, Identifiable, Sendable {
    /// From 20% of the shape size up to the shape size.
    case reduce
    /// From the shape size up to twice that.
    case enlarge

    /// Stable identity for pickers.
    var id: Int { rawValue }

    /// The name shown in the controls and accepted on the command line.
    var title: String {
        switch self {
        case .reduce: "Reduce"
        case .enlarge: "Enlarge"
        }
    }
}
