import simd

/// The position and motion of the tour camera in the image plane. Being a value, it can be
/// copied to try a course out before taking it.
nonisolated struct TourFlight: Sendable {
    var position: SIMD2<Float>
    var heading: Float
    private var turnRate: Float = 0

    /// Starts a flight that is not turning.
    init(position: SIMD2<Float>, heading: Float) {
        self.position = position
        self.heading = heading
    }

    /// Flies towards `spot` for at most `length`, ramping the turn rate so that every change of
    /// course eases in and out. Returns each step's position and heading. It stops early on
    /// arrival, or after most of a circle rather than circling on.
    mutating func fly(towards spot: SIMD2<Float>, length: Float,
                      within bounds: SIMD2<Float>) -> [(position: SIMD2<Float>, heading: Float)] {
        let maxTurn = TourRoute.step / TourRoute.turnRadius
        let turnEase = maxTurn * 0.02
        var path: [(position: SIMD2<Float>, heading: Float)] = []
        var turned: Float = 0
        while simd_distance(position, spot) > 1, turned < .pi * 1.5,
              Float(path.count) * TourRoute.step < length {
            let offset = spot - position
            var wanted = atan2(offset.y, offset.x)
            // Never fly off the image: curve back towards the middle.
            let ahead = position + SIMD2(cos(heading), sin(heading)) * TourRoute.turnRadius * 2
            if abs(ahead.x) > bounds.x || abs(ahead.y) > bounds.y {
                wanted = atan2(-position.y, -position.x)
            }
            let difference = TourRoute.wrapped(wanted - heading)
            // The fastest turn that can still ease to a stop on the wanted course.
            let desired = (difference < 0 ? -1 : 1)
                * min(maxTurn, sqrt(2 * turnEase * abs(difference)))
            turnRate += simd_clamp(desired - turnRate, -turnEase, turnEase)
            heading += turnRate
            turned += abs(turnRate)
            position += SIMD2(cos(heading), sin(heading)) * TourRoute.step
            path.append((position, heading))
        }
        return path
    }
}
