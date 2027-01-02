import SwiftUI

/// The main screen: the 3D view with a frame rate read-out and an inspector of controls.
struct ContentView: View {
    @Bindable var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    /// True when the inspector is showing as a sheet over the picture, as on a phone.
    private var controlsAreSheet: Bool {
        #if os(iOS)
        sizeClass == .compact && model.showsControls
        #else
        false
        #endif
    }

    var body: some View {
        NavigationStack {
            MetalSceneView(model: model)
                // The toolbar stays clear of the picture so that all of it is framed. The 3D scene
                // may run under the controls, but the unaltered picture must not be covered.
                .ignoresSafeArea(edges: model.hasScene ? [.horizontal, .bottom] : [])
                .background {
                    Color(.sRGB, red: model.settings.background.red,
                          green: model.settings.background.green,
                          blue: model.settings.background.blue)
                        .ignoresSafeArea()
                }
                .overlay(alignment: .topLeading) {
                    FrameRateLabel(framesPerSecond: model.framesPerSecond)
                }
                .overlay(alignment: .bottom) {
                    if let video = model.shownVideo {
                        VideoControlBar(video: video)
                    }
                }
                .dropDestination(for: DroppedMedia.self) { items, _ in
                    Task { await model.open(dropped: items) }
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(model.showsControls ? "Hide Controls" : "Show Controls",
                               systemImage: "sidebar.trailing") {
                            model.showsControls.toggle()
                        }
                    }
                }
                #if os(iOS)
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
                #endif
        }
        .modifier(FileDialogs(model: model, isActive: !controlsAreSheet))
        .inspector(isPresented: $model.showsControls) {
            ControlPanel(model: model)
                .modifier(FileDialogs(model: model, isActive: controlsAreSheet))
                .inspectorColumnWidth(min: 280, ideal: 340, max: 420)
                .presentationDetents([.fraction(0.3), .medium, .large])
                .presentationBackgroundInteraction(.enabled)
        }
        #if os(macOS)
        .sheet(isPresented: $model.showsScreenChooser) {
            ScreenChooserView(model: model)
        }
        #endif
        .preferredColorScheme(.dark)
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                model.becameActive()
            }
        }
        .task {
            #if os(iOS)
            // iPad has room to show the controls beside the picture from the start.
            if sizeClass == .regular {
                model.showsControls = true
            }
            #endif
            await model.start()
        }
    }
}
