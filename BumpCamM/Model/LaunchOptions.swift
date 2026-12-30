import Foundation

/// Command line options used for testing:
/// `--image=PATH --video=PATH --shape=NAME --height=MODE --invert-height --size=MODE --size-mode=NAME
/// --columns=N --mode=NAME --orbit=YAW,PITCH --shot=OUT.png --shot-ui --delay=SECONDS`.
nonisolated struct LaunchOptions: Sendable {
    private let values: [String: String]

    /// Parses arguments of the form `--key` or `--key=value`; others are ignored.
    init(arguments: [String] = CommandLine.arguments) {
        var parsed: [String: String] = [:]
        for argument in arguments where argument.hasPrefix("--") {
            let parts = argument.dropFirst(2).split(separator: "=", maxSplits: 1)
            guard let key = parts.first else { continue }
            parsed[String(key)] = parts.count > 1 ? String(parts[1]) : "true"
        }
        values = parsed
    }

    /// An image or video file to open at launch.
    var mediaPath: String? { values["image"] ?? values["video"] }
    /// Where to save a screenshot before quitting.
    var shotPath: String? { values["shot"] }
    /// True to include the controls in the screenshot.
    var shotIncludesUI: Bool { values["shot-ui"] != nil }
    /// Seconds to wait before the screenshot.
    var delay: Double { values["delay"].flatMap(Double.init) ?? 1.5 }

    /// Initial yaw and pitch in degrees.
    var orbit: (yaw: Float, pitch: Float)? {
        guard let parts = values["orbit"]?.split(separator: ","), parts.count == 2,
              let yaw = Float(parts[0]), let pitch = Float(parts[1]) else { return nil }
        return (yaw, pitch)
    }

    /// Overrides saved settings with any given on the command line.
    func apply(to settings: inout AppSettings) {
        if let shape = values["shape"].flatMap(ShapeKind.init(rawValue:)) {
            settings.shape = shape
        }
        if let name = values["height"],
           let mode = ChannelMode.allCases.first(where: { $0.title == name }) {
            settings.heightMode = mode
        }
        if let name = values["size"],
           let mode = ChannelMode.allCases.first(where: { $0.title == name }) {
            settings.sizeMode = mode
        }
        if let name = values["size-mode"],
           let direction = SizeDirection.allCases.first(where: { $0.title == name }) {
            settings.sizeDirection = direction
        }
        if values["invert-height"] != nil {
            settings.heightInvert = true
        }
        if let columns = values["columns"].flatMap(Int.init) {
            settings.columns = min(max(columns, 2), 512)
        }
        if let name = values["mode"],
           let mode = ColorMode.allCases.first(where: { $0.title == name }) {
            settings.colorMode = mode
        }
    }
}
