import MetalKit
import SwiftUI

#if os(macOS)
/// Hosts the Metal view in SwiftUI on the Mac.
struct MetalSceneView: NSViewRepresentable {
    let model: AppModel

    /// Creates the interactive Metal view.
    func makeNSView(context: Context) -> InteractiveMTKView {
        InteractiveMTKView(model: model)
    }

    /// Nothing to update: the renderer observes the model directly.
    func updateNSView(_ view: InteractiveMTKView, context: Context) {}
}
#else
/// Hosts the Metal view in SwiftUI on iPhone and iPad.
struct MetalSceneView: UIViewRepresentable {
    let model: AppModel

    /// Creates the interactive Metal view.
    func makeUIView(context: Context) -> InteractiveMTKView {
        InteractiveMTKView(model: model)
    }

    /// Nothing to update: the renderer observes the model directly.
    func updateUIView(_ view: InteractiveMTKView, context: Context) {}
}
#endif
