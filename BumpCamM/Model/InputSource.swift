/// One entry in the input picker.
nonisolated enum InputSource: Hashable, Identifiable, Sendable {
    case demo
    case image(name: String)
    case video(name: String)
    case camera(CameraDevice)
    case screen(name: String)

    /// A stable identity used for picker selection.
    var id: String {
        switch self {
        case .demo: "demo"
        case .image: "image"
        case .video: "video"
        case .camera(let device): "camera-\(device.id)"
        case .screen: "screen"
        }
    }

    /// The text shown in the input picker.
    var title: String {
        switch self {
        case .demo: "Demo pattern"
        case .image(let name): "Image: \(name)"
        case .video(let name): "Video: \(name)"
        case .camera(let device): device.name
        case .screen(let name): "Screen Capture: \(name)"
        }
    }
}
