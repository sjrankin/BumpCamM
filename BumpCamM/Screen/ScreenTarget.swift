#if os(macOS)
import ScreenCaptureKit

/// One window or display offered for capture.
struct ScreenTarget: Identifiable {
    enum Source {
        case window(SCWindow)
        /// A display, and the application to leave out of it: this one.
        case display(SCDisplay, excluding: [SCRunningApplication])
    }

    let id: String
    let name: String
    let source: Source

    /// What to stream for this target.
    var selection: ScreenSelection {
        let filter = switch source {
        case .window(let window):
            SCContentFilter(desktopIndependentWindow: window)
        case .display(let display, let excluded):
            // Leaving this app out avoids a picture of a picture of a picture.
            SCContentFilter(display: display, excludingApplications: excluded,
                            exceptingWindows: [])
        }
        return ScreenSelection(filter: filter, name: name)
    }

    /// Whether a window is one a person would choose: an ordinary window of a reasonable size
    /// that belongs to another application. Menus, the Dock, and the like are on other layers.
    nonisolated static func isOffered(
        layer: Int, size: CGSize, processID: pid_t?, ownProcessID: pid_t, application: String?
    ) -> Bool {
        layer == 0 && size.width >= 100 && size.height >= 60 && processID != ownProcessID
            && application?.isEmpty == false
    }

    /// The other applications' windows on screen, then the displays. Throws if screen
    /// recording has not been allowed.
    static func available() async throws -> [ScreenTarget] {
        let content = try await SCShareableContent.excludingDesktopWindows(
            true, onScreenWindowsOnly: true)
        let ownID = ProcessInfo.processInfo.processIdentifier
        let windows = content.windows.filter { window in
            isOffered(layer: window.windowLayer, size: window.frame.size,
                      processID: window.owningApplication?.processID, ownProcessID: ownID,
                      application: window.owningApplication?.applicationName)
        }
        .map { window in
            let parts = [window.owningApplication?.applicationName, window.title]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
            return ScreenTarget(id: "window-\(window.windowID)",
                                name: parts.joined(separator: " - "), source: .window(window))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        let excluded = content.applications.filter { $0.processID == ownID }
        let displays = content.displays.enumerated().map { index, display in
            ScreenTarget(
                id: "display-\(display.displayID)",
                name: "Display \(index + 1) (\(display.width) × \(display.height))",
                source: .display(display, excluding: excluded))
        }
        return windows + displays
    }

    var isWindow: Bool {
        if case .window = source { true } else { false }
    }
}
#endif
