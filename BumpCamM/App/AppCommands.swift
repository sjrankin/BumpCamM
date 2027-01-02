import SwiftUI

/// Menu bar commands and keyboard shortcuts.
struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Image or Video…", systemImage: "photo") {
                model.chooseFile(of: [.image, .movie])
            }
            .keyboardShortcut("o")
            #if os(macOS)
            Button("Screen Capture…", systemImage: "macwindow.on.rectangle") {
                model.chooseScreen()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            #endif
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save Image…", systemImage: "square.and.arrow.down") {
                Task { await model.saveImage() }
            }
            .keyboardShortcut("s")
        }
        CommandGroup(before: .toolbar) {
            Button(model.showsControls ? "Hide Controls" : "Show Controls",
                   systemImage: "sidebar.trailing") {
                model.showsControls.toggle()
            }
            .keyboardShortcut("h", modifiers: [])
            Button("Reset View", systemImage: "arrow.counterclockwise") {
                model.resetView()
            }
            .keyboardShortcut("0")
            .disabled(!model.hasScene)
            Button("Tour", systemImage: "airplane") {
                model.startTour()
            }
            .keyboardShortcut("t")
            .disabled(!model.hasScene)
        }
    }
}
