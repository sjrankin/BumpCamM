/// Per cell geometry of the two wireframes, expressed as neighbor offsets.
nonisolated struct WireMesh {
    /// Two triangles joining a node with its right, lower and diagonal neighbors.
    var fill: [WireVertex]
    /// Two segments: to the node on the right and the one below.
    var lines: [WireVertex]

    /// Builds the fill and line vertices.
    init() {
        let corners: [SIMD2<Float>] = [[0, 0], [1, 0], [0, -1], [1, 0], [1, -1], [0, -1]]
        fill = corners.map { WireVertex(offset: $0, isFill: 1) }
        let ends: [SIMD2<Float>] = [[0, 0], [1, 0], [0, 0], [0, -1]]
        lines = ends.map { WireVertex(offset: $0, isFill: 0) }
    }
}
