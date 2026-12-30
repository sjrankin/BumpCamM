import Foundation
import simd

/// A pre-planned flight over the relief: evenly spaced points with the heading and altitude at
/// each, so walking along it has constant speed. Courses change only in wide arcs.
nonisolated struct TourRoute: Sendable {
    /// Flight length in seconds.
    static let seconds: Float = 240
    /// Seconds for the approach to the start and the return at the end.
    static let approachSeconds: Float = 2.5
    /// How far ahead of itself the camera looks.
    static let viewDistance: Float = 3
    /// Height kept above the surface.
    static let lift: Float = 0.4
    /// Flying speed in scene units per second.
    static let speed: Float = 0.9
    /// The smallest turning circle.
    static let turnRadius: Float = 2.5
    /// Path sampling step.
    static let step: Float = 0.05
    /// Distance along the path inspected for blocks to clear.
    static let lookAhead: Float = 3
    /// The stretch flown before choosing a course again.
    static let legLength: Float = 1.5
    /// How far along each candidate course is judged before choosing.
    static let horizon: Float = 9
    /// Evenly spread directions tried at each choice, besides the spots in the image.
    static let headingChoices = 12

    var points: [SIMD2<Float>]
    var headings: [Float]
    var altitudes: [Float]

    /// Plans a route on a background thread.
    @concurrent
    static func planned(over field: HeightField) async -> TourRoute {
        var generator = SystemRandomNumberGenerator()
        return TourRoute(field: field, using: &generator)
    }

    /// Plans a flight that keeps the camera looking at detail. At each turn it tries courses
    /// towards high and low spots all over the image and takes the one with most to see.
    init(field: HeightField, using generator: inout some RandomNumberGenerator) {
        var visited: Set<Int> = []
        var sightings = TourSightings()
        let totalLength = Self.speed * Self.seconds
        let bounds = field.halfExtent * 0.95
        var wantHigh = true

        let first = HeightField.unvisitedRegions(&visited)[0]
        var flight = TourFlight(
            position: field.bestSpot(in: first, wantHigh: false, using: &generator),
            heading: Float.random(in: -.pi ... .pi, using: &generator))
        var path = [flight.position]
        var courses = [flight.heading]

        while Float(path.count) * Self.step < totalLength {
            var bestSpot: SIMD2<Float>?
            var bestRegion: Int?
            var bestScore = -Float.infinity
            let unvisited = Set(HeightField.unvisitedRegions(&visited))
            let regions = HeightField.regionColumns * HeightField.regionRows
            // High and low spots all over the image, then points all around the camera.
            let spots = (0..<regions).map { region in
                (region: Int?.some(region),
                 spot: field.bestSpot(in: region, wantHigh: wantHigh, using: &generator))
            }
            let around = (0..<Self.headingChoices).map { choice in
                let angle = flight.heading
                    + Float(choice) / Float(Self.headingChoices) * 2 * .pi
                let spot = flight.position + SIMD2(cos(angle), sin(angle)) * Self.horizon
                return (region: Int?.none, spot: spot)
            }
            for candidate in spots + around {
                var trial = flight
                let course = trial.fly(towards: candidate.spot, length: Self.horizon,
                                       within: bounds)
                guard !course.isEmpty else { continue }
                // Regions not yet visited get a slight preference, to spread the tour around.
                let isNew = candidate.region.map(unvisited.contains) ?? false
                let score = sightings.worth(of: course, over: field) + (isNew ? 0.05 : 0)
                if score > bestScore {
                    bestScore = score
                    bestSpot = candidate.spot
                    bestRegion = candidate.region
                }
            }
            // With nowhere to go, fly straight ahead.
            let forward = SIMD2(cos(flight.heading), sin(flight.heading))
            let bestLeg = flight.fly(towards: bestSpot ?? flight.position + forward * Self.horizon,
                                     length: Self.legLength, within: bounds)
            sightings.add(bestLeg)
            if let bestRegion {
                visited.insert(bestRegion)
            }
            wantHigh.toggle()
            path += bestLeg.map(\.position)
            courses += bestLeg.map(\.heading)
        }

        // Altitude: clear every block top within a wide window along the path (so climbing
        // starts early), then blur with a narrower radius so it never dips below what is needed.
        let needed = path.map { field.clearanceHeight(at: $0) + Self.lift }
        let window = Int(Self.lookAhead / Self.step)
        var smoothed = needed.indices.map { index in
            needed[max(index - window, 0)...min(index + window, needed.count - 1)].max() ?? 0
        }
        for _ in 0..<3 {
            smoothed = Self.boxBlur(smoothed, radius: window / 3)
        }

        points = path
        headings = courses
        altitudes = smoothed
    }

    /// Wraps an angle into -pi..<pi.
    static func wrapped(_ angle: Float) -> Float {
        let turn = 2 * Float.pi
        let shifted = (angle + .pi).truncatingRemainder(dividingBy: turn)
        return (shifted < 0 ? shifted + turn : shifted) - .pi
    }

    /// Running mean over a window of `radius` samples on each side.
    static func boxBlur(_ values: [Float], radius: Int) -> [Float] {
        var output = values
        var running: Float = 0
        var low = 0
        var high = -1
        for index in values.indices {
            while high < min(index + radius, values.count - 1) {
                high += 1
                running += values[high]
            }
            while low < max(index - radius, 0) {
                running -= values[low]
                low += 1
            }
            output[index] = running / Float(high - low + 1)
        }
        return output
    }
}
