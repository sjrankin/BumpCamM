import SwiftUI

/// The application: one window that quits the app when closed.
@main
struct BumpCamMApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        #if os(macOS)
        Window("BumpCamM", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 640, minHeight: 400)
        }
        .defaultSize(width: 1280, height: 800)
        .commands {
            AppCommands(model: model)
        }
        #else
        WindowGroup {
            ContentView(model: model)
        }
        .commands {
            AppCommands(model: model)
        }
        #endif
    }
}
