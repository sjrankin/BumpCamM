/// Every user adjustable value. The defaults match the original program.
nonisolated struct AppSettings: Codable, Equatable, Sendable {
    var shape = ShapeKind.blocks
    var heightMode = ChannelMode.brightness
    var heightInvert = false
    var heightAmount = 2.0
    var columns = 64
    var shapeSize = 0.95
    /// What varies each shape's size. `none` draws every shape at `shapeSize`.
    var sizeMode = ChannelMode.none
    /// Whether `sizeMode` makes shapes smaller or larger than `shapeSize`.
    var sizeDirection = SizeDirection.reduce
    var colorMode = ColorMode.color
    var levels = 4.0
    var metallic = 0.0
    var roughness = 0.55
    var light = 1.0
    var shadows = true
    var mirror = true
    var flipVertical = false
    /// Whether a screen capture includes the pointer.
    var showsPointer = true
    var background = BackgroundColor.black
    var sourceKind = SourceKind.camera
    /// The display name of the last opened image, which is kept in Application Support.
    var imageName = ""
    /// The display name of the last opened video, which is kept in Application Support.
    var videoName = ""

    /// The column counts offered in the controls.
    static let columnChoices = [16, 32, 48, 64, 96, 128, 192]

    /// The named finish for the current sliders. Setting it moves the sliders.
    var finish: SurfaceFinish {
        get { SurfaceFinish.matching(metallic: metallic, roughness: roughness) }
        set {
            guard let preset = newValue.preset else { return }
            metallic = preset.metallic
            roughness = preset.roughness
        }
    }
}
