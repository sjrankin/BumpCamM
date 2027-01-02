#if os(macOS)
import CoreGraphics
import Testing
@testable import BumpCamM

/// Tests of which windows are offered for capture.
struct ScreenTargetTests {
    @Test func offersOnlyOtherApplicationsOrdinaryWindows() {
        func isOffered(layer: Int = 0, width: CGFloat = 800, processID: pid_t = 20,
                       application: String? = "Safari") -> Bool {
            ScreenTarget.isOffered(
                layer: layer, size: CGSize(width: width, height: 600), processID: processID,
                ownProcessID: 10, application: application)
        }
        #expect(isOffered())
        #expect(!isOffered(processID: 10))
        #expect(!isOffered(layer: 25))
        #expect(!isOffered(width: 30))
        #expect(!isOffered(application: ""))
    }
}
#endif
