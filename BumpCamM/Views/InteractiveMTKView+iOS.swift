#if os(iOS)
import MetalKit
import UIKit

/// The Metal view with touch and pointer camera control. UIKit recognizers are used because
/// SwiftUI has no two-finger drag or scroll gesture.
final class InteractiveMTKView: MTKView, UIGestureRecognizerDelegate {
    private let model: AppModel

    /// Creates a view drawn by the model's renderer and installs the gestures.
    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero, device: model.renderer.device)
        colorPixelFormat = RenderPipelines.colorFormat
        depthStencilPixelFormat = RenderPipelines.depthFormat
        sampleCount = RenderPipelines.sampleCount
        delegate = model.renderer

        let orbit = UIPanGestureRecognizer(target: self, action: #selector(handleOrbit))
        orbit.maximumNumberOfTouches = 1
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan))
        pan.minimumNumberOfTouches = 2
        pan.allowedScrollTypesMask = .all
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch))
        let reset = UITapGestureRecognizer(target: self, action: #selector(handleReset))
        reset.numberOfTapsRequired = 2
        for recognizer in [orbit, pan, pinch, reset] {
            recognizer.delegate = self
            addGestureRecognizer(recognizer)
        }
    }

    /// Storyboards are not used.
    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Keeps the model informed of the size used for saved images.
    override func layoutSubviews() {
        super.layoutSubviews()
        model.viewPixelSize = CGSize(width: bounds.width * contentScaleFactor,
                                     height: bounds.height * contentScaleFactor)
    }

    /// Lets two-finger dragging and pinching work together.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }

    /// The movement since the last callback.
    private func delta(of recognizer: UIPanGestureRecognizer) -> SIMD2<Float> {
        let translation = recognizer.translation(in: self)
        recognizer.setTranslation(.zero, in: self)
        return SIMD2(Float(translation.x), Float(translation.y))
    }

    /// One finger rotates; with Command held on a keyboard, it moves the image.
    @objc private func handleOrbit(_ recognizer: UIPanGestureRecognizer) {
        let movement = delta(of: recognizer)
        if recognizer.modifierFlags.contains(.command) {
            model.renderer.camera.pan(by: movement)
        } else {
            model.renderer.camera.orbit(by: movement)
        }
    }

    /// Two fingers, or trackpad scrolling, move the image.
    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        model.renderer.camera.pan(by: delta(of: recognizer))
    }

    /// Pinching zooms.
    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        model.renderer.camera.zoom(by: 1 / max(Float(recognizer.scale), 0.01))
        recognizer.scale = 1
    }

    /// A double-tap resets the view.
    @objc private func handleReset(_ recognizer: UITapGestureRecognizer) {
        model.resetView()
    }
}
#endif
