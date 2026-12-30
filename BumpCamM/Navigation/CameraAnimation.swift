/// An automatic camera movement in progress.
nonisolated enum CameraAnimation: Sendable {
    /// Easing back to the home framing.
    case glide(from: CameraPose, duration: Float)
    /// Easing to the start of a tour.
    case approach(from: CameraPose, route: TourRoute)
    /// Flying the tour route at constant speed.
    case tour(route: TourRoute)
}
