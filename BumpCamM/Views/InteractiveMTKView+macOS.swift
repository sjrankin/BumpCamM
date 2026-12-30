#if os(macOS)
import AppKit
import MetalKit

/// The Metal view with mouse and trackpad camera control.
final class InteractiveMTKView: MTKView {
    private let model: AppModel

    /// Creates a view drawn by the model's renderer.
    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero, device: model.renderer.device)
        colorPixelFormat = RenderPipelines.colorFormat
        depthStencilPixelFormat = RenderPipelines.depthFormat
        sampleCount = RenderPipelines.sampleCount
        delegate = model.renderer
    }

    /// Storyboards are not used.
    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var acceptsFirstResponder: Bool { true }

    /// Lets a drag begin with the click that activates the window.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Keeps the model informed of the size used for saved images.
    override func layout() {
        super.layout()
        model.viewPixelSize = convertToBacking(bounds).size
    }

    /// A double-click resets the view.
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            model.resetView()
        }
    }

    /// Drag rotates; Command-drag moves the image.
    override func mouseDragged(with event: NSEvent) {
        let delta = SIMD2(Float(event.deltaX), Float(event.deltaY))
        if event.modifierFlags.contains(.command) {
            model.renderer.camera.pan(by: delta)
        } else {
            model.renderer.camera.orbit(by: delta)
        }
    }

    /// Right-drag moves the image.
    override func rightMouseDragged(with event: NSEvent) {
        model.renderer.camera.pan(by: SIMD2(Float(event.deltaX), Float(event.deltaY)))
    }

    /// Middle-drag moves the image.
    override func otherMouseDragged(with event: NSEvent) {
        model.renderer.camera.pan(by: SIMD2(Float(event.deltaX), Float(event.deltaY)))
    }

    /// A mouse wheel zooms; trackpad scrolling moves the image.
    override func scrollWheel(with event: NSEvent) {
        if event.hasPreciseScrollingDeltas {
            model.renderer.camera.pan(
                by: SIMD2(Float(event.scrollingDeltaX), Float(event.scrollingDeltaY)))
        } else if event.scrollingDeltaY != 0 {
            model.renderer.camera.zoom(by: event.scrollingDeltaY > 0 ? 0.9 : 1.1)
        }
    }

    /// Pinching zooms.
    override func magnify(with event: NSEvent) {
        model.renderer.camera.zoom(by: 1 / max(1 + Float(event.magnification), 0.01))
    }
}
#endif
