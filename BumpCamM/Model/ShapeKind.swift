/// The shapes that can be drawn once per grid cell, or none at all.
nonisolated enum ShapeKind: String, CaseIterable, Codable, Identifiable, Sendable {
    /// No shapes: the picture itself, unaltered. Not called `none`, which reads as `Optional.none`.
    case picture = "None"
    case blocks = "Blocks"
    case spheres = "Spheres"
    case cones = "Cones"
    case pyramids = "Pyramids"
    case cylinders = "Cylinders"
    case rings = "Rings"
    case squares = "Squares"
    case circles = "Circles"
    case triangles = "Triangles"
    case diamonds = "Diamonds"
    case hexagons = "Hexagons"
    case stars = "Stars"
    case huePointers = "Hue Pointers"
    case wireframe = "Wireframe"
    case filledWireframe = "Filled Wireframe"

    /// The display name, which is also the identity.
    var id: String { rawValue }

    /// True for prisms spanning z = -0.5...0.5, which are stretched into bars instead of lifted.
    var isBar: Bool {
        switch self {
        case .blocks, .rings, .circles, .triangles, .diamonds, .hexagons, .stars, .huePointers:
            true
        case .picture, .spheres, .cones, .pyramids, .cylinders, .squares, .wireframe,
             .filledWireframe:
            false
        }
    }

    /// True for the two continuous wireframes, which join neighboring cells.
    var isWireframe: Bool { self == .wireframe || self == .filledWireframe }
}
