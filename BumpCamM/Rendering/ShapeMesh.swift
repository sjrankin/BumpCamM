import Foundation
import simd

/// Triangle vertices of one solid shape. Every shape fits a 1 by 1 cell and faces +Z.
nonisolated struct ShapeMesh {
    var vertices: [MeshVertex] = []

    /// Builds the mesh for a solid shape. Wireframes and `picture` return an empty mesh.
    init(_ shape: ShapeKind) {
        switch shape {
        case .blocks:
            addPrism(Self.polygon(4, radius: sqrt(0.5), start: .pi / 4))
        case .spheres:
            addSphere(segments: 20, stacks: 11)
        case .cones:
            addCylinder(topRadius: 0, bottomRadius: 0.5, segments: 24, start: 0)
        case .pyramids:
            addCylinder(topRadius: 0, bottomRadius: 0.5, segments: 4, start: .pi / 4)
        case .cylinders:
            addCylinder(topRadius: 0.5, bottomRadius: 0.5, segments: 24, start: 0)
        case .rings:
            addPrism(Self.polygon(32, radius: 0.5, start: 0),
                     hole: Self.polygon(32, radius: 0.3, start: 0), smooth: true)
        case .squares:
            let corners: [SIMD2<Float>] = [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]
            for index in [0, 1, 2, 0, 2, 3] {
                add(SIMD3(corners[index], 0), normal: [0, 0, 1])
            }
        case .circles:
            addPrism(Self.polygon(32, radius: 0.5, start: 0), smooth: true)
        case .triangles:
            addPrism(Self.polygon(3, radius: 0.5, start: .pi / 2))
        case .diamonds:
            addPrism(Self.polygon(4, radius: 0.5, start: 0))
        case .hexagons:
            addPrism(Self.polygon(6, radius: 0.5, start: 0))
        case .stars:
            addPrism(Self.star(5, outer: 0.5, innerRatio: 0.42, start: .pi / 2))
        case .huePointers:
            // An arrowhead pointing up at hue 0. The notch keeps the fan from the origin valid.
            addPrism([[0, 0.5], [-0.2, -0.5], [0, -0.36], [0.2, -0.5]])
        case .picture, .wireframe, .filledWireframe:
            break
        }
    }

    /// Regular polygon outline, counterclockwise.
    static func polygon(_ count: Int, radius: Float, start: Float) -> [SIMD2<Float>] {
        (0..<count).map { index in
            let angle = start + 2 * .pi * Float(index) / Float(count)
            return SIMD2(cos(angle), sin(angle)) * radius
        }
    }

    /// Star outline alternating between `outer` and `outer * innerRatio`.
    static func star(_ points: Int, outer: Float, innerRatio: Float,
                     start: Float) -> [SIMD2<Float>] {
        (0..<points * 2).map { index in
            let radius = index.isMultiple(of: 2) ? outer : outer * innerRatio
            let angle = start + 2 * .pi * Float(index) / Float(points * 2)
            return SIMD2(cos(angle), sin(angle)) * radius
        }
    }

    /// Appends one vertex.
    private mutating func add(_ position: SIMD3<Float>, normal: SIMD3<Float>) {
        vertices.append(MeshVertex(position: position, normal: normal))
    }

    /// Appends a flat triangle.
    private mutating func addTriangle(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>,
                                      normal: SIMD3<Float>) {
        add(a, normal: normal)
        add(b, normal: normal)
        add(c, normal: normal)
    }

    /// Extrudes a counterclockwise outline (star-shaped about the origin) from z = -0.5 to 0.5.
    /// A `hole` with the same point count makes a ring; `smooth` rounds the side walls.
    private mutating func addPrism(_ outline: [SIMD2<Float>], hole: [SIMD2<Float>]? = nil,
                                   smooth: Bool = false) {
        let front = SIMD3<Float>(0, 0, 1)
        for index in outline.indices {
            let next = (index + 1) % outline.count
            let a = outline[index]
            let b = outline[next]
            if let hole {
                let ia = hole[index]
                let ib = hole[next]
                for (z, normal) in [(Float(0.5), front), (Float(-0.5), -front)] {
                    addTriangle(SIMD3(a, z), SIMD3(ia, z), SIMD3(ib, z), normal: normal)
                    addTriangle(SIMD3(a, z), SIMD3(ib, z), SIMD3(b, z), normal: normal)
                }
                // The inner wall faces the center.
                let inner = ib - ia
                let inward = simd_normalize(SIMD3(-inner.y, inner.x, 0))
                addWall(ib, ia, normalA: smooth ? SIMD3(-simd_normalize(ib), 0) : inward,
                        normalB: smooth ? SIMD3(-simd_normalize(ia), 0) : inward)
            } else {
                for (z, normal) in [(Float(0.5), front), (Float(-0.5), -front)] {
                    addTriangle(SIMD3(0, 0, z), SIMD3(a, z), SIMD3(b, z), normal: normal)
                }
            }
            let edge = b - a
            let flat = simd_normalize(SIMD3(edge.y, -edge.x, 0))
            addWall(a, b, normalA: smooth ? SIMD3(simd_normalize(a), 0) : flat,
                    normalB: smooth ? SIMD3(simd_normalize(b), 0) : flat)
        }
    }

    /// One side wall of a prism from `a` to `b`.
    private mutating func addWall(_ a: SIMD2<Float>, _ b: SIMD2<Float>,
                                  normalA: SIMD3<Float>, normalB: SIMD3<Float>) {
        add(SIMD3(a, 0.5), normal: normalA)
        add(SIMD3(b, 0.5), normal: normalB)
        add(SIMD3(b, -0.5), normal: normalB)
        add(SIMD3(a, 0.5), normal: normalA)
        add(SIMD3(b, -0.5), normal: normalB)
        add(SIMD3(a, -0.5), normal: normalA)
    }

    /// A sphere of radius 0.5 with its poles on the Y axis.
    private mutating func addSphere(segments: Int, stacks: Int) {
        /// The unit normal at a grid point.
        func point(_ segment: Int, _ stack: Int) -> SIMD3<Float> {
            let polar = .pi * Float(stack) / Float(stacks)
            let around = 2 * .pi * Float(segment) / Float(segments)
            return SIMD3(sin(polar) * sin(around), cos(polar), sin(polar) * cos(around))
        }
        for stack in 0..<stacks {
            for segment in 0..<segments {
                let quad = [point(segment, stack), point(segment + 1, stack),
                            point(segment + 1, stack + 1), point(segment, stack + 1)]
                for index in [0, 1, 2, 0, 2, 3] {
                    add(quad[index] * 0.5, normal: quad[index])
                }
            }
        }
    }

    /// A cylinder or cone of height 1 whose axis is +Z, with smooth side normals.
    private mutating func addCylinder(topRadius: Float, bottomRadius: Float,
                                      segments: Int, start: Float) {
        let outline = Self.polygon(segments, radius: 1, start: start)
        let slope = bottomRadius - topRadius
        for index in outline.indices {
            let a = outline[index]
            let b = outline[(index + 1) % outline.count]
            let topA = SIMD3(a * topRadius, 0.5)
            let topB = SIMD3(b * topRadius, 0.5)
            let bottomA = SIMD3(a * bottomRadius, -0.5)
            let bottomB = SIMD3(b * bottomRadius, -0.5)
            let normalA = simd_normalize(SIMD3(a, slope))
            let normalB = simd_normalize(SIMD3(b, slope))
            add(bottomA, normal: normalA)
            add(bottomB, normal: normalB)
            add(topB, normal: normalB)
            add(bottomA, normal: normalA)
            add(topB, normal: normalB)
            add(topA, normal: normalA)
            addTriangle([0, 0, -0.5], bottomB, bottomA, normal: [0, 0, -1])
            if topRadius > 0 {
                addTriangle([0, 0, 0.5], topA, topB, normal: [0, 0, 1])
            }
        }
    }
}
