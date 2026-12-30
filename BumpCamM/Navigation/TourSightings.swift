import simd

/// Remembers what a tour has already looked at, so that it favors fresh sights over repeats and
/// anything over blank space.
nonisolated struct TourSightings: Sendable {
    /// Distance along a path between the points judged.
    private static let spacing = Int(0.5 / TourRoute.step)

    private var counts: [SIMD2<Int>: Float] = [:]

    /// The average worth, 0 to 1, of the views along a path.
    func worth(of path: [(position: SIMD2<Float>, heading: Float)],
               over field: HeightField) -> Float {
        let views = Self.views(along: path)
        let total = views.reduce(Float(0)) { total, view in
            // A view seen often is worth a little less than a new one, and far more than a blank.
            let freshness = 0.85 + 0.15 / (1 + counts[Self.tile(view), default: 0])
            return total + field.interest(at: view) * freshness
        }
        return total / Float(max(views.count, 1))
    }

    /// Records the views along a path as seen.
    mutating func add(_ path: [(position: SIMD2<Float>, heading: Float)]) {
        for view in Self.views(along: path) {
            counts[Self.tile(view), default: 0] += 0.25
        }
    }

    /// The spots the camera looks at from points spread along a path.
    private static func views(
        along path: [(position: SIMD2<Float>, heading: Float)]
    ) -> [SIMD2<Float>] {
        stride(from: 0, to: path.count, by: spacing).map { index in
            let step = path[index]
            return step.position
                + SIMD2(cos(step.heading), sin(step.heading)) * TourRoute.viewDistance
        }
    }

    /// The square, two units on a side, that holds a view.
    private static func tile(_ view: SIMD2<Float>) -> SIMD2<Int> {
        SIMD2(Int((view.x / 2).rounded(.down)), Int((view.y / 2).rounded(.down)))
    }
}
