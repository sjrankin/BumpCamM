import simd
import Testing
@testable import BumpCamM

/// Tests of camera control.
struct OrbitCameraTests {
    /// The home position faces the grid from far enough to show all of it.
    @Test func homeFramesGrid() {
        var camera = OrbitCamera()
        camera.resize(to: [1280, 800])
        let halfTangent = tan(OrbitCamera.fieldOfView / 2)
        let expected = max(4.5 / halfTangent, 8 / (halfTangent * 1.6)) * 1.1
        #expect(abs(camera.eye.z - (expected + 0.5)) < 0.001)
        #expect(!camera.hasMoved)
    }

    /// Pitch is limited, and an animated reset returns home.
    @Test func orbitThenReset() {
        var camera = OrbitCamera()
        let home = camera.pose
        camera.orbit(by: [100, -10_000])
        #expect(camera.pitch == 1.5)
        #expect(camera.hasMoved)
        camera.resetViewAnimated()
        #expect(camera.isAnimating)
        for _ in 0..<60 {
            camera.update(seconds: 1.0 / 60)
        }
        camera.update(seconds: 0.1)
        #expect(!camera.isAnimating)
        #expect(simd_distance(camera.pose.target, home.target) < 0.001)
        #expect(camera.pitch == 0)
    }

    /// Dragging the image right moves the camera's target left.
    @Test func panFollowsDrag() {
        var camera = OrbitCamera()
        camera.pan(by: [50, 0])
        #expect(camera.pose.target.x < 0)
    }

    /// A tour looks horizontally with the relief's up as screen up.
    @Test func tourPoseIsLevel() {
        let field = HeightField(columns: 16, rows: 9, cell: 1,
                                heights: Array(repeating: 1, count: 144))
        var generator = SystemRandomNumberGenerator()
        let route = TourRoute(field: field, using: &generator)
        let pose = OrbitCamera.tourPose(route, at: 0.5)
        let up = pose.orientation.act([0, 1, 0])
        #expect(simd_distance(up, [0, 0, 1]) < 0.001)
    }
}
