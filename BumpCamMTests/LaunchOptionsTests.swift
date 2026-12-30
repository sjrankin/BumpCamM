import Testing
@testable import BumpCamM

/// Tests of command line parsing.
struct LaunchOptionsTests {
    /// Options override settings, and names with spaces are accepted.
    @Test func overridesSettings() {
        let options = LaunchOptions(arguments: [
            "app", "--shape=Filled Wireframe", "--height=Hue", "--columns=96",
            "--size=Red", "--size-mode=Enlarge",
            "--mode=Grayscale", "--invert-height", "--orbit=20,-15"
        ])
        var settings = AppSettings()
        options.apply(to: &settings)
        #expect(settings.shape == .filledWireframe)
        #expect(settings.heightMode == .hue)
        #expect(settings.columns == 96)
        #expect(settings.sizeMode == .red)
        #expect(settings.sizeDirection == .enlarge)
        #expect(settings.colorMode == .grayscale)
        #expect(settings.heightInvert)
        #expect(options.orbit?.yaw == 20)
        #expect(options.orbit?.pitch == -15)
    }

    /// Without options the settings are untouched.
    @Test func emptyArgumentsChangeNothing() {
        var settings = AppSettings()
        LaunchOptions(arguments: ["app"]).apply(to: &settings)
        #expect(settings == AppSettings())
    }
}
