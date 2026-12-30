import Foundation
import simd

/// A CPU copy of the grid's surface heights, used to fly the camera over the relief.
/// Cell (i, j) sits at x = (i - (columns - 1) / 2) * cell, y = ((rows - 1) / 2 - j) * cell.
nonisolated struct HeightField: Sendable {
    static let regionColumns = 4
    static let regionRows = 3
    /// No block top may come within this distance (scene units) of the camera's path.
    static let clearanceRadius: Float = 0.7
    /// How far around a spot to look for changes in height when judging its interest.
    static let interestRadius: Float = 1
    /// The change in height, as a share of the whole relief's, that makes a spot fully
    /// interesting.
    static let interestShare: Float = 0.2

    let columns: Int
    let rows: Int
    let cell: Float
    private var values: [Float]
    /// The unsmoothed block tops, widened by the camera's body.
    private let clearance: [Float]
    /// How much there is to see around each cell, from 0 (blank) to 1.
    private let detail: [Float]

    /// Creates a field from row-major heights.
    init(columns: Int, rows: Int, cell: Float, heights: [Float]) {
        precondition(heights.count == columns * rows, "Height count must match the grid")
        self.columns = columns
        self.rows = rows
        self.cell = cell
        values = heights
        clearance = Self.maxFilter(heights, columns: columns, rows: rows,
                                   radius: Int((Self.clearanceRadius / cell).rounded(.up)))
        detail = Self.detail(of: heights, columns: columns, rows: rows, cell: cell)
        // Blocks make the raw heights jagged; blur so the camera glides rather than jitters.
        for _ in 0..<2 {
            blur()
        }
    }

    /// Half the grid's extent in scene units.
    var halfExtent: SIMD2<Float> {
        SIMD2(Float(columns - 1), Float(rows - 1)) * cell * 0.5
    }

    /// Smoothed, bilinearly interpolated height at a scene position.
    func height(at position: SIMD2<Float>) -> Float {
        let half = halfExtent
        let fx = simd_clamp(position.x / cell + Float(columns - 1) * 0.5, 0, Float(columns - 1))
        let fy = simd_clamp(half.y / cell - position.y / cell, 0, Float(rows - 1))
        let x0 = Int(fx.rounded(.down))
        let y0 = Int(fy.rounded(.down))
        let x1 = min(x0 + 1, columns - 1)
        let y1 = min(y0 + 1, rows - 1)
        let tx = fx - Float(x0)
        let top = simd_mix(value(x0, y0), value(x1, y0), tx)
        let bottom = simd_mix(value(x0, y1), value(x1, y1), tx)
        return simd_mix(top, bottom, fy - Float(y0))
    }

    /// Height the camera must stay above: the tallest actual block top within
    /// `clearanceRadius`. Unlike `height(at:)` this is not smoothed, so it never undershoots.
    func clearanceHeight(at position: SIMD2<Float>) -> Float {
        let half = halfExtent
        let x = (position.x / cell + Float(columns - 1) * 0.5).rounded()
        let y = (half.y / cell - position.y / cell).rounded()
        let column = Int(simd_clamp(x, 0, Float(columns - 1)))
        let row = Int(simd_clamp(y, 0, Float(rows - 1)))
        return clearance[row * columns + column]
    }

    /// How much there is to see around a scene position, from 0 (flat, or off the image) to 1.
    func interest(at position: SIMD2<Float>) -> Float {
        let half = halfExtent
        guard abs(position.x) <= half.x, abs(position.y) <= half.y else { return 0 }
        let column = Int((position.x / cell + Float(columns - 1) * 0.5).rounded())
        let row = Int((half.y / cell - position.y / cell).rounded())
        return detail[min(max(row, 0), rows - 1) * columns + min(max(column, 0), columns - 1)]
    }

    /// Regions of the image not yet in `visited`, which is emptied once all have had a turn.
    static func unvisitedRegions(_ visited: inout Set<Int>) -> [Int] {
        let count = regionColumns * regionRows
        if visited.count >= count {
            visited.removeAll()
        }
        return (0..<count).filter { !visited.contains($0) }
    }

    /// The highest (or lowest) of a few random spots inside a region.
    func bestSpot(in region: Int, wantHigh: Bool,
                  using generator: inout some RandomNumberGenerator) -> SIMD2<Float> {
        let half = halfExtent * 0.9
        let size = half * 2 / SIMD2(Float(Self.regionColumns), Float(Self.regionRows))
        let index = SIMD2(Float(region % Self.regionColumns), Float(region / Self.regionColumns))
        let origin = -half + index * size
        var best = origin + size * 0.5
        var bestHeight: Float = wantHigh ? -.infinity : .infinity
        for _ in 0..<10 {
            let random = SIMD2(Float.random(in: 0...1, using: &generator),
                               Float.random(in: 0...1, using: &generator))
            let spot = origin + random * size
            let spotHeight = height(at: spot)
            if wantHigh ? spotHeight > bestHeight : spotHeight < bestHeight {
                best = spot
                bestHeight = spotHeight
            }
        }
        return best
    }

    /// The smoothed value of one cell.
    private func value(_ x: Int, _ y: Int) -> Float {
        values[y * columns + x]
    }

    /// The range of heights around each cell, scaled so that 1 is plenty to look at.
    private static func detail(of heights: [Float], columns: Int, rows: Int,
                               cell: Float) -> [Float] {
        let radius = max(Int((interestRadius / cell).rounded()), 1)
        let highest = maxFilter(heights, columns: columns, rows: rows, radius: radius)
        let lowest = maxFilter(heights.map { -$0 }, columns: columns, rows: rows,
                               radius: radius).map { -$0 }
        let relief = (heights.max() ?? 0) - (heights.min() ?? 0)
        guard relief > 0 else { return Array(repeating: 0, count: heights.count) }
        return zip(highest, lowest).map { min(($0 - $1) / (relief * interestShare), 1) }
    }

    /// Separable square max filter: each cell gets the tallest value within `radius` cells.
    private static func maxFilter(_ source: [Float], columns: Int, rows: Int,
                                  radius: Int) -> [Float] {
        var across = source
        for y in 0..<rows {
            for x in 0..<columns {
                let range = max(x - radius, 0)...min(x + radius, columns - 1)
                across[y * columns + x] = range.reduce(-.infinity) {
                    max($0, source[y * columns + $1])
                }
            }
        }
        var output = across
        for x in 0..<columns {
            for y in 0..<rows {
                let range = max(y - radius, 0)...min(y + radius, rows - 1)
                output[y * columns + x] = range.reduce(-.infinity) {
                    max($0, across[$1 * columns + x])
                }
            }
        }
        return output
    }

    /// One 3 by 3 box blur pass over the smoothed values.
    private mutating func blur() {
        var output = values
        for y in 0..<rows {
            for x in 0..<columns {
                var total: Float = 0
                var count: Float = 0
                for ny in max(y - 1, 0)...min(y + 1, rows - 1) {
                    for nx in max(x - 1, 0)...min(x + 1, columns - 1) {
                        total += values[ny * columns + nx]
                        count += 1
                    }
                }
                output[y * columns + x] = total / count
            }
        }
        values = output
    }
}
