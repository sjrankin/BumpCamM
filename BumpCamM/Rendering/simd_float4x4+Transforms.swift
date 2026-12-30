import simd

/// The transforms the renderer needs.
extension simd_float4x4 {
    /// A translation matrix.
    nonisolated init(translation t: SIMD3<Float>) {
        self = matrix_identity_float4x4
        columns.3 = SIMD4(t, 1)
    }

    /// A right-handed perspective projection with Metal's 0...1 depth range.
    nonisolated static func perspective(verticalFOV: Float, aspect: Float,
                                        near: Float, far: Float) -> simd_float4x4 {
        let y = 1 / tan(verticalFOV * 0.5)
        let z = far / (near - far)
        return simd_float4x4(columns: (
            SIMD4(y / aspect, 0, 0, 0),
            SIMD4(0, y, 0, 0),
            SIMD4(0, 0, z, -1),
            SIMD4(0, 0, z * near, 0)
        ))
    }

    /// An orthographic view and projection along `lightDirection` (towards the light) that
    /// tightly contains the box from `minimum` to `maximum`.
    nonisolated static func shadowProjection(lightDirection: SIMD3<Float>,
                                             minimum: SIMD3<Float>,
                                             maximum: SIMD3<Float>) -> simd_float4x4 {
        let back = simd_normalize(lightDirection)
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), back))
        let up = simd_cross(back, right)
        let view = simd_float4x4(columns: (
            SIMD4(right.x, up.x, back.x, 0),
            SIMD4(right.y, up.y, back.y, 0),
            SIMD4(right.z, up.z, back.z, 0),
            SIMD4(0, 0, 0, 1)
        ))
        var low = SIMD3<Float>(repeating: .infinity)
        var high = SIMD3<Float>(repeating: -.infinity)
        for index in 0..<8 {
            let corner = SIMD3<Float>(index & 1 == 0 ? minimum.x : maximum.x,
                                      index & 2 == 0 ? minimum.y : maximum.y,
                                      index & 4 == 0 ? minimum.z : maximum.z)
            let p = view * SIMD4(corner, 1)
            low = simd_min(low, SIMD3(p.x, p.y, p.z))
            high = simd_max(high, SIMD3(p.x, p.y, p.z))
        }
        let size = high - low
        // Nearest to the light (largest z) maps to depth 0.
        let projection = simd_float4x4(columns: (
            SIMD4(2 / size.x, 0, 0, 0),
            SIMD4(0, 2 / size.y, 0, 0),
            SIMD4(0, 0, -1 / size.z, 0),
            SIMD4(-(high.x + low.x) / size.x, -(high.y + low.y) / size.y, high.z / size.z, 1)
        ))
        return projection * view
    }
}
