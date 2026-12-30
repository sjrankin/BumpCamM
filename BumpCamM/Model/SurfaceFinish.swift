/// Named surface finishes, each a combination of the metallic and roughness settings.
nonisolated enum SurfaceFinish: String, CaseIterable, Identifiable, Sendable {
    case matte = "Matte"
    case satin = "Satin"
    case glossy = "Glossy"
    case metallic = "Metallic"
    /// Shown when the sliders do not match any preset.
    case custom = "Custom"

    /// The display name, which is also the identity.
    var id: String { rawValue }

    /// The slider values this finish sets, or nil for `custom`.
    var preset: (metallic: Double, roughness: Double)? {
        switch self {
        case .matte: (0.0, 0.95)
        case .satin: (0.0, 0.55)
        case .glossy: (0.0, 0.15)
        case .metallic: (0.9, 0.3)
        case .custom: nil
        }
    }

    /// The preset matching these values, or `custom`.
    static func matching(metallic: Double, roughness: Double) -> SurfaceFinish {
        allCases.first { finish in
            guard let preset = finish.preset else { return false }
            return abs(preset.metallic - metallic) < 0.0001
                && abs(preset.roughness - roughness) < 0.0001
        } ?? .custom
    }
}
