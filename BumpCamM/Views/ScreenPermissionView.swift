#if os(macOS)
import SwiftUI

/// Explains how to allow screen recording when the windows cannot be listed.
struct ScreenPermissionView: View {
    let message: String
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label("Screen Recording Is Not Allowed", systemImage: "rectangle.dashed.badge.record")
        } description: {
            Text("""
                Turn on BumpCamM in System Settings > Privacy & Security > Screen & System \
                Audio Recording, then quit and reopen BumpCamM.
                """)
            Text(message)
                .textSelection(.enabled)
        } actions: {
            Button("Open System Settings", systemImage: "gear") {
                let address = "x-apple.systempreferences:com.apple.preference.security"
                    + "?Privacy_ScreenCapture"
                if let url = URL(string: address) {
                    openURL(url)
                }
            }
        }
    }
}
#endif
