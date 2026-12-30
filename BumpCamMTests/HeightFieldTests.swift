import Testing
@testable import BumpCamM

/// Tests of the CPU height field used by the tour.
struct HeightFieldTests {
    /// Clearance is never below a block that is within reach, although heights are smoothed.
    @Test func clearanceDoesNotUndershootSpike() {
        var heights = [Float](repeating: 0, count: 81)
        heights[40] = 5
        let field = HeightField(columns: 9, rows: 9, cell: 0.5, heights: heights)
        #expect(field.clearanceHeight(at: .zero) == 5)
        #expect(field.clearanceHeight(at: [0.5, 0.5]) == 5)
        #expect(field.height(at: .zero) < 5)
    }

    /// Every region is offered again once all have been visited.
    @Test func regionsResetAfterAllVisited() {
        var visited = Set(0..<12)
        #expect(HeightField.unvisitedRegions(&visited).count == 12)
        #expect(visited.isEmpty)
    }
}
