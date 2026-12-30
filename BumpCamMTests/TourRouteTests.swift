import simd
import Testing
@testable import BumpCamM

/// Tests of the planned flight.
struct TourRouteTests {
    /// The route is long enough, evenly spaced, stays near the image and clears the surface.
    @Test func routeIsSmoothAndClear() {
        let columns = 64
        let rows = 36
        let heights = (0..<columns * rows).map { Float($0 % 7) * 0.3 }
        let field = HeightField(columns: columns, rows: rows, cell: 0.25, heights: heights)
        var generator = SystemRandomNumberGenerator()
        let route = TourRoute(field: field, using: &generator)

        #expect(Float(route.points.count) * TourRoute.step >= TourRoute.speed * TourRoute.seconds)
        #expect(route.headings.count == route.points.count)
        #expect(route.altitudes.count == route.points.count)
        for index in 1..<route.points.count {
            let distance = simd_distance(route.points[index - 1], route.points[index])
            #expect(abs(distance - TourRoute.step) < 0.001)
        }
        for (point, altitude) in zip(route.points, route.altitudes) {
            #expect(altitude >= field.clearanceHeight(at: point) + TourRoute.lift - 0.01)
            #expect(abs(point.x) < field.halfExtent.x + 8)
            #expect(abs(point.y) < field.halfExtent.y + 8)
        }
    }

    /// With detail in only one half of the image, the camera mostly looks there.
    @Test func looksAtDetail() {
        let columns = 64
        let rows = 36
        // Bumps on the left, nothing on the right.
        let heights = (0..<columns * rows).map { index in
            index % columns < columns / 2 ? Float(index % 5) * 0.4 : 0
        }
        let field = HeightField(columns: columns, rows: rows, cell: 0.25, heights: heights)
        // Fixed seeds keep the flights, and so the result, the same on every run.
        var looking = 0
        var total = 0
        for seed in 1...4 {
            var generator = SeededGenerator(seed: UInt64(seed))
            let route = TourRoute(field: field, using: &generator)
            looking += zip(route.points, route.headings).count { point, heading in
                let view = point + SIMD2(cos(heading), sin(heading)) * TourRoute.viewDistance
                return field.interest(at: view) > 0.5
            }
            total += route.points.count
        }
        // Half the image is blank, and so is everything around it.
        #expect(Float(looking) / Float(total) > 0.6)
    }

    /// Angles wrap into -pi..<pi.
    @Test func anglesWrap() {
        #expect(abs(TourRoute.wrapped(3 * .pi / 2) + .pi / 2) < 0.0001)
        #expect(abs(TourRoute.wrapped(-3 * .pi / 2) - .pi / 2) < 0.0001)
    }
}
