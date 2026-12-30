import simd

/// Where the orbit rig is, which way it faces and how far back the camera sits.
nonisolated struct CameraPose: Equatable, Sendable {
    var target: SIMD3<Float>
    var orientation: simd_quatf
    var distance: Float

    /// Blends two poses; `t` runs from 0 to 1.
    static func interpolate(_ from: CameraPose, _ to: CameraPose, t: Float) -> CameraPose {
        CameraPose(target: simd_mix(from.target, to.target, SIMD3(repeating: t)),
                   orientation: simd_slerp(from.orientation, to.orientation, t),
                   distance: simd_mix(from.distance, to.distance, t))
    }
}
