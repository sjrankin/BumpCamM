import Foundation
import simd

/// Orbit, pan and zoom camera with an animated reset and a tour.
nonisolated struct OrbitCamera: Sendable {
    /// Vertical field of view in radians.
    static let fieldOfView: Float = 40 * .pi / 180
    /// Seconds taken by the animated reset.
    static let resetDuration: Float = 0.75

    /// Size of the grid to frame, in scene units.
    var fitSize = SIMD2<Float>(16, 9)
    /// Size of the view in points.
    private(set) var viewportSize = SIMD2<Float>(1280, 800)

    private(set) var yaw: Float = 0
    private(set) var pitch: Float = 0
    private var distance: Float = 20
    private var target = SIMD3<Float>(0, 0, 0.5)
    /// True once the user has moved the camera, which stops automatic refitting.
    private(set) var hasMoved = false
    /// Set while gliding or touring, when the camera follows this instead of yaw and pitch.
    private var look: simd_quatf?
    private var animation: CameraAnimation?
    private var elapsed: Float = 0

    /// Creates a camera in its home position.
    init() {
        resetView()
    }

    /// True while a glide or tour is running.
    var isAnimating: Bool { animation != nil }

    /// The current position and direction.
    var pose: CameraPose {
        CameraPose(target: target,
                   orientation: look ?? Self.orientation(yaw: yaw, pitch: pitch),
                   distance: distance)
    }

    /// The camera's position in the scene.
    var eye: SIMD3<Float> {
        let pose = pose
        return pose.target + pose.orientation.act(SIMD3(0, 0, pose.distance))
    }

    /// The world-to-camera transform.
    var viewMatrix: simd_float4x4 {
        let pose = pose
        return simd_float4x4(pose.orientation.inverse) * simd_float4x4(translation: -eye)
    }

    /// The framing that shows the whole grid face-on.
    var homePose: CameraPose {
        let halfTangent = tan(Self.fieldOfView * 0.5)
        let aspect = viewportSize.x / max(viewportSize.y, 1)
        let fit = max(fitSize.y * 0.5 / halfTangent,
                      fitSize.x * 0.5 / (halfTangent * max(aspect, 0.01)))
        return CameraPose(target: SIMD3(0, 0, 0.5),
                          orientation: simd_quatf(ix: 0, iy: 0, iz: 0, r: 1),
                          distance: fit * 1.1)
    }

    /// Yaw about Y followed by pitch about X.
    static func orientation(yaw: Float, pitch: Float) -> simd_quatf {
        simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
            * simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0))
    }

    /// Records a new view size, refitting if the user has not moved the camera.
    mutating func resize(to size: SIMD2<Float>) {
        guard size != viewportSize else { return }
        viewportSize = size
        refit()
    }

    /// Jumps to the home framing and stops any animation.
    mutating func resetView() {
        stopAnimation()
        let home = homePose
        yaw = 0
        pitch = 0
        target = home.target
        distance = home.distance
        hasMoved = false
    }

    /// Refits only if the user has not moved the camera.
    mutating func refit() {
        if !hasMoved {
            resetView()
        }
    }

    /// Glides back to the home framing.
    mutating func resetViewAnimated(duration: Float = OrbitCamera.resetDuration) {
        let from = pose
        stopAnimation()
        hasMoved = false
        look = from.orientation
        animation = .glide(from: from, duration: duration)
    }

    /// Flies to the start of `route`, follows it, then glides home.
    mutating func startTour(_ route: TourRoute) {
        let from = pose
        stopAnimation()
        hasMoved = true
        look = from.orientation
        animation = .approach(from: from, route: route)
    }

    /// Places the camera at fixed angles.
    mutating func setOrbit(yawDegrees: Float, pitchDegrees: Float) {
        stopAnimation()
        yaw = yawDegrees * .pi / 180
        pitch = pitchDegrees * .pi / 180
        hasMoved = true
    }

    /// Orbits by a drag of `delta` points (y grows downwards).
    mutating func orbit(by delta: SIMD2<Float>) {
        stopAnimation()
        yaw -= delta.x * 0.005
        pitch = simd_clamp(pitch - delta.y * 0.005, -1.5, 1.5)
        hasMoved = true
    }

    /// Moves the image so it follows a drag of `delta` points (y grows downwards).
    mutating func pan(by delta: SIMD2<Float>) {
        stopAnimation()
        let scale = 2 * distance * tan(Self.fieldOfView * 0.5) / max(viewportSize.y, 1)
        let orientation = pose.orientation
        let right = orientation.act(SIMD3(1, 0, 0))
        let up = orientation.act(SIMD3(0, 1, 0))
        target += (-right * delta.x + up * delta.y) * scale
        hasMoved = true
    }

    /// Multiplies the camera distance by `factor`.
    mutating func zoom(by factor: Float) {
        stopAnimation()
        distance = simd_clamp(distance * factor, 1, 200)
        hasMoved = true
    }

    /// Stops any glide or tour; manual control carries on from the direction being faced.
    mutating func stopAnimation() {
        animation = nil
        elapsed = 0
        if let look {
            let back = look.act(SIMD3(0, 0, 1))
            pitch = asin(simd_clamp(-back.y, -1, 1))
            yaw = atan2(back.x, back.z)
            self.look = nil
        }
    }

    /// Advances any animation by `seconds`.
    mutating func update(seconds: Float) {
        guard let animation else { return }
        elapsed += seconds
        switch animation {
        case .glide(let from, let duration):
            let progress = min(elapsed / duration, 1)
            apply(.interpolate(from, homePose, t: Self.ease(progress)))
            if progress >= 1 {
                resetView()
            }
        case .approach(let from, let route):
            let progress = min(elapsed / TourRoute.approachSeconds, 1)
            apply(.interpolate(from, Self.tourPose(route, at: 0), t: Self.ease(progress)))
            if progress >= 1 {
                self.animation = .tour(route: route)
                elapsed = 0
            }
        case .tour(let route):
            let progress = min(elapsed / TourRoute.seconds, 1)
            apply(Self.tourPose(route, at: progress))
            if progress >= 1 {
                resetViewAnimated(duration: TourRoute.approachSeconds)
            }
        }
    }

    /// The pose a fraction `progress` of the way along a route: looking along the heading in the
    /// image plane, with +Z (the relief's up) as screen up.
    static func tourPose(_ route: TourRoute, at progress: Float) -> CameraPose {
        let last = route.points.count - 1
        let along = progress * Float(last)
        let index = max(min(Int(along), last - 1), 0)
        let next = min(index + 1, last)
        let fraction = along - Float(index)
        let point = simd_mix(route.points[index], route.points[next], SIMD2(repeating: fraction))
        let turn = TourRoute.wrapped(route.headings[next] - route.headings[index])
        let course = route.headings[index] + turn * fraction
        let altitude = simd_mix(route.altitudes[index], route.altitudes[next], fraction)

        let forward = SIMD3<Float>(cos(course), sin(course), 0)
        let back = -forward
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 0, 1), back))
        let up = simd_cross(back, right)
        let orientation = simd_quatf(simd_float3x3(columns: (right, up, back)))
        let target = SIMD3(point.x, point.y, altitude) + forward * TourRoute.viewDistance
        return CameraPose(target: target, orientation: orientation,
                          distance: TourRoute.viewDistance)
    }

    /// Quadratic ease-in, ease-out.
    static func ease(_ t: Float) -> Float {
        t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)
    }

    /// Moves to an animated pose.
    private mutating func apply(_ pose: CameraPose) {
        target = pose.target
        look = pose.orientation
        distance = pose.distance
    }
}
