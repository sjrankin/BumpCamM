import simd
import Testing
@testable import BumpCamM

/// Tests of the generated shape meshes.
struct ShapeMeshTests {
    /// Every solid shape has whole triangles that fit the unit cell and unit length normals.
    @Test(arguments: ShapeKind.allCases.filter { !$0.isWireframe && $0 != .picture })
    func fitsUnitCell(shape: ShapeKind) {
        let vertices = ShapeMesh(shape).vertices
        #expect(!vertices.isEmpty)
        #expect(vertices.count.isMultiple(of: 3))
        for vertex in vertices {
            #expect(simd_reduce_max(simd_abs(vertex.position)) <= 0.5001)
            #expect(abs(simd_length(vertex.normal) - 1) < 0.001)
        }
    }

    /// The wireframes use their own neighbor meshes.
    @Test func wireframesHaveNoSolidMesh() {
        #expect(ShapeMesh(.wireframe).vertices.isEmpty)
        #expect(WireMesh().fill.count == 6)
        #expect(WireMesh().lines.count == 4)
    }
}
