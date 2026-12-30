import Testing
@testable import BumpCamM

/// Tests of the named surface finishes.
struct SurfaceFinishTests {
    /// Each preset is recognized from its own slider values.
    @Test func presetsRoundTrip() {
        for finish in SurfaceFinish.allCases where finish != .custom {
            var settings = AppSettings()
            settings.finish = finish
            #expect(settings.finish == finish)
        }
    }

    /// Other slider values are Custom, and choosing Custom changes nothing.
    @Test func otherValuesAreCustom() {
        var settings = AppSettings()
        settings.roughness = 0.4
        #expect(settings.finish == .custom)
        settings.finish = .custom
        #expect(settings.roughness == 0.4)
    }
}
