import CoreGraphics
import CoreVideo
import MetalKit
import simd

/// Draws the grid of shapes with Metal and owns the orbit camera.
///
/// Pipeline: source texture, then the `pixellate` kernel (one pixel per cell), then instanced
/// vertex shaders that read that texture, so changing a setting or a frame costs no CPU work.
@MainActor
final class Renderer: NSObject, MTKViewDelegate {
    /// Scene width of the whole grid.
    static let sceneWidth: Float = 16
    /// White ambient light energy.
    static let ambientEnergy: Float = 0.45
    /// Diameter of a wireframe node dot relative to a solid shape of the same settings, small
    /// enough that the wires stay visible between the largest dots.
    static let dotScale: Float = 0.6
    /// Unit vector towards the light (pitched down 25 degrees, turned 18 degrees).
    static let lightDirection = SIMD3<Float>(0.2800, 0.4226, 0.8620)

    let device: MTLDevice
    var camera = OrbitCamera()
    /// Called about twice a second with the measured frame rate.
    var onFrameRate: ((Int) -> Void)?

    /// The values to draw with. Changes are picked up by the next frame.
    var settings = AppSettings() {
        didSet {
            guard settings != oldValue else { return }
            if settings.columns != oldValue.columns {
                rebuildGrid()
            }
            needsPixellate = true
            needsShadow = true
        }
    }

    private(set) var columns = 64
    private(set) var rows = 36

    private let queue: MTLCommandQueue
    private let pipelines: RenderPipelines
    private let shadowMap: MTLTexture
    private let demoTexture: MTLTexture
    private let wireMesh = WireMesh()
    private var meshes: [ShapeKind: (buffer: MTLBuffer, count: Int)] = [:]
    private var textureCache: CVMetalTextureCache?

    private var source: RenderSource
    private var sourceTexture: MTLTexture
    /// Keeps the camera or video frame alive while its texture is in use.
    private var liveTexture: CVMetalTexture?
    private var sourceIsCamera = false
    private var aspect: Float = 16.0 / 9.0
    private var cells: MTLTexture
    private var needsPixellate = true
    private var needsShadow = true
    private var lastFrameTime = CACurrentMediaTime()
    private var frameCount = 0
    private var frameCountStart = CACurrentMediaTime()

    /// Creates the Metal resources and starts with the demo pattern.
    override init() {
        // Metal is available on every supported device, so failure here is unrecoverable.
        do {
            guard let device = MTLCreateSystemDefaultDevice(),
                  let queue = device.makeCommandQueue() else { throw RendererError.noDevice }
            self.device = device
            self.queue = queue
            pipelines = try RenderPipelines(device: device)
            shadowMap = try Self.makeShadowMap(device: device)
            demoTexture = try Self.makeDemoTexture(device: device, queue: queue,
                                                   pipeline: pipelines.demo)
            cells = try Self.makeCellTexture(device: device, columns: 64, rows: 36)
        } catch {
            fatalError("Metal could not be set up: \(error)")
        }
        source = .still(demoTexture)
        sourceTexture = demoTexture
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &textureCache)
    }

    /// Size of the whole grid in scene units.
    var sceneSize: SIMD2<Float> {
        SIMD2(Self.sceneWidth, Float(rows) * Self.sceneWidth / Float(columns))
    }

    // MARK: Sources

    /// Shows the built-in demo pattern.
    func showDemo() {
        show(still: demoTexture)
    }

    /// Uploads an image, with mipmaps, ready to be shown.
    func makeTexture(from image: CGImage) -> MTLTexture? {
        let width = image.width
        let height = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue
              ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: true)
        guard let data = context.data,
              let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                        withBytes: data, bytesPerRow: context.bytesPerRow)
        if texture.mipmapLevelCount > 1,
           let commands = queue.makeCommandBuffer(),
           let blit = commands.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
            commands.commit()
        }
        return texture
    }

    /// Shows a still texture.
    func show(still texture: MTLTexture) {
        source = .still(texture)
        sourceTexture = texture
        sourceIsCamera = false
        liveTexture = nil
        sourceChanged()
    }

    /// Shows live frames from `mailbox`. The previous picture stays until a frame arrives.
    func show(camera mailbox: FrameMailbox) {
        source = .camera(mailbox)
        needsPixellate = true
    }

    /// Shows captured frames from `mailbox`. The previous picture stays until a frame arrives.
    func show(screen mailbox: FrameMailbox) {
        source = .screen(mailbox)
        sourceIsCamera = false
        needsPixellate = true
    }

    /// Shows the frames of `video`. The previous picture stays until a frame arrives.
    func show(video: VideoPlayback) {
        source = .video(video)
        needsPixellate = true
    }

    /// True once a frame from the current camera has arrived.
    var hasCameraFrame: Bool { sourceIsCamera }

    /// Adopts the size of the new source.
    private func sourceChanged() {
        needsPixellate = true
        needsShadow = true
        let newAspect = Float(sourceTexture.width) / Float(max(sourceTexture.height, 1))
        if abs(newAspect - aspect) > 0.001 {
            aspect = newAspect
            rebuildGrid()
        }
    }

    /// Recreates the cell texture for the column count and source shape.
    private func rebuildGrid() {
        columns = min(max(settings.columns, 2), 512)
        rows = max(1, Int((Float(columns) / aspect).rounded()))
        rows = min(rows, 2048)
        if let texture = try? Self.makeCellTexture(device: device, columns: columns, rows: rows) {
            cells = texture
        }
        needsPixellate = true
        needsShadow = true
        camera.fitSize = sceneSize
        camera.refit()
    }

    /// Wraps the newest live frame in a texture without copying it.
    private func takeLiveFrame() {
        let pixelBuffer: CVPixelBuffer?
        let isCamera: Bool
        switch source {
        case .still:
            return
        case .camera(let mailbox):
            pixelBuffer = mailbox.take()?.pixelBuffer
            isCamera = true
        case .screen(let mailbox):
            pixelBuffer = mailbox.take()?.pixelBuffer
            isCamera = false
        case .video(let video):
            pixelBuffer = video.takeFrame()
            isCamera = false
        }
        guard let pixelBuffer, let textureCache else { return }
        var wrapper: CVMetalTexture?
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        CVMetalTextureCacheCreateTextureFromImage(
            nil, textureCache, pixelBuffer, nil, .bgra8Unorm, width, height, 0, &wrapper)
        guard let wrapper, let texture = CVMetalTextureGetTexture(wrapper) else { return }
        liveTexture = wrapper
        sourceTexture = texture
        sourceIsCamera = isCamera
        sourceChanged()
    }

    // MARK: Uniforms

    /// The grid values passed to the shaders.
    private var gridUniforms: GridUniforms {
        GridUniforms(
            gridSize: SIMD2(UInt32(columns), UInt32(rows)),
            cellSize: Self.sceneWidth / Float(columns),
            heightAmount: Float(settings.heightAmount),
            heightMode: Int32(settings.heightMode.rawValue),
            heightInvert: settings.heightInvert ? 1 : 0,
            colorMode: Int32(settings.colorMode.rawValue),
            levels: Float(settings.levels),
            shapeSize: Float(settings.shapeSize),
            sizeMode: Int32(settings.sizeMode.rawValue),
            sizeEnlarge: settings.sizeDirection == .enlarge ? 1 : 0,
            huePointer: settings.shape == .huePointers ? 1 : 0,
            barMode: settings.shape.isBar ? 1 : 0,
            metallic: Float(settings.metallic),
            roughness: Float(settings.roughness))
    }

    /// The camera and light values for a view of the given width to height ratio.
    private func sceneUniforms(viewAspect: Float) -> SceneUniforms {
        let projection = simd_float4x4.perspective(
            verticalFOV: OrbitCamera.fieldOfView, aspect: viewAspect, near: 0.05, far: 500)
        let half = sceneSize * 0.5 + 1
        let light = simd_float4x4.shadowProjection(
            lightDirection: Self.lightDirection,
            minimum: SIMD3(-half.x, -half.y, -1),
            maximum: SIMD3(half.x, half.y, Float(settings.heightAmount) + 1.5))
        return SceneUniforms(
            viewProjection: projection * camera.viewMatrix,
            lightViewProjection: light,
            cameraPosition: camera.eye,
            lightDirection: Self.lightDirection,
            backgroundColor: settings.background.linear,
            lightEnergy: Float(settings.light),
            ambientEnergy: Self.ambientEnergy,
            shadowsEnabled: settings.shadows ? 1 : 0)
    }

    // MARK: Encoding

    /// Re-reduces the source and redraws the shadow map when something changed. Neither depends
    /// on the camera, so a still picture costs only the final pass per frame.
    private func encodePreparation(into commands: MTLCommandBuffer) {
        if needsPixellate, let encoder = commands.makeComputeCommandEncoder() {
            let isCamera = sourceIsCamera
            var uniforms = PixellateUniforms(
                sourceSize: SIMD2(Float(sourceTexture.width), Float(sourceTexture.height)),
                gridSize: SIMD2(Float(columns), Float(rows)),
                flipX: settings.mirror && isCamera ? 1 : 0,
                flipY: settings.flipVertical ? 1 : 0,
                hasMipmaps: sourceTexture.mipmapLevelCount > 1 ? 1 : 0)
            encoder.setComputePipelineState(pipelines.pixellate)
            encoder.setTexture(sourceTexture, index: 0)
            encoder.setTexture(cells, index: 1)
            encoder.setBytes(&uniforms, length: MemoryLayout<PixellateUniforms>.stride, index: 0)
            Self.dispatch(encoder, pipelines.pixellate, width: columns, height: rows)
            encoder.endEncoding()
            needsPixellate = false
        }
        guard needsShadow, settings.shadows, settings.shape != .picture else { return }
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = shadowMap
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        pass.depthAttachment.clearDepth = 1
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        var scene = sceneUniforms(viewAspect: 1)
        scene.viewProjection = scene.lightViewProjection
        encodeGeometry(encoder, scene: scene, shadowPass: true)
        encoder.endEncoding()
        needsShadow = false
    }

    /// Draws every cell, either into the shadow map or into the view.
    private func encodeGeometry(_ encoder: MTLRenderCommandEncoder, scene: SceneUniforms,
                                shadowPass: Bool) {
        var grid = gridUniforms
        var scene = scene
        let instances = columns * rows
        encoder.setDepthStencilState(pipelines.depthState)
        encoder.setCullMode(.none)
        if shadowPass {
            encoder.setDepthBias(0.001, slopeScale: 2, clamp: 0.01)
        }
        encoder.setVertexBytes(&grid, length: MemoryLayout<GridUniforms>.stride, index: 1)
        encoder.setVertexBytes(&scene, length: MemoryLayout<SceneUniforms>.stride, index: 2)
        encoder.setVertexTexture(cells, index: 0)
        if !shadowPass {
            encoder.setFragmentBytes(&grid, length: MemoryLayout<GridUniforms>.stride, index: 1)
            encoder.setFragmentBytes(&scene, length: MemoryLayout<SceneUniforms>.stride, index: 2)
            encoder.setFragmentTexture(shadowMap, index: 1)
        }

        switch settings.shape {
        case .picture:
            // Drawn by `encodePicture`, with no camera, light or shadow.
            return
        case .wireframe:
            // Unlit lines cast no visible shadow.
            guard !shadowPass else { return }
            encodeWires(encoder, pipelines.wires, wireMesh.lines, .line, lift: 0)
            encodeDots(encoder, pipelines.dots, grid: grid)
        case .filledWireframe:
            encodeWires(encoder, shadowPass ? pipelines.wireShadow : pipelines.filled,
                        wireMesh.fill, .triangle, lift: 0)
            if !shadowPass {
                encodeWires(encoder, pipelines.filledWires, wireMesh.lines, .line, lift: 0.03)
                encodeDots(encoder, pipelines.filledDots, grid: grid)
            }
        default:
            guard let mesh = mesh(for: settings.shape) else { return }
            encoder.setRenderPipelineState(shadowPass ? pipelines.shapeShadow : pipelines.shapes)
            encoder.setVertexBuffer(mesh.buffer, offset: 0, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: mesh.count,
                                   instanceCount: instances)
        }
    }

    /// Draws one of the wireframe layers.
    private func encodeWires(_ encoder: MTLRenderCommandEncoder, _ pipeline: MTLRenderPipelineState,
                             _ vertices: [WireVertex], _ type: MTLPrimitiveType, lift: Float) {
        var lift = lift
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(vertices, length: MemoryLayout<WireVertex>.stride * vertices.count,
                               index: 0)
        encoder.setVertexBytes(&lift, length: MemoryLayout<Float>.stride, index: 3)
        encoder.drawPrimitives(type: type, vertexStart: 0, vertexCount: vertices.count,
                               instanceCount: columns * rows)
    }

    /// Marks each wireframe node with a dot sized by the size mode. "None" draws no dots.
    private func encodeDots(_ encoder: MTLRenderCommandEncoder,
                            _ pipeline: MTLRenderPipelineState, grid: GridUniforms) {
        guard settings.sizeMode != .none, let mesh = mesh(for: .spheres) else { return }
        var grid = grid
        grid.shapeSize *= Self.dotScale
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(mesh.buffer, offset: 0, index: 0)
        encoder.setVertexBytes(&grid, length: MemoryLayout<GridUniforms>.stride, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: mesh.count,
                               instanceCount: columns * rows)
    }

    /// The vertex buffer of a solid shape, built on first use.
    private func mesh(for shape: ShapeKind) -> (buffer: MTLBuffer, count: Int)? {
        if let cached = meshes[shape] { return cached }
        let vertices = ShapeMesh(shape).vertices
        guard !vertices.isEmpty,
              let buffer = device.makeBuffer(
                bytes: vertices, length: MemoryLayout<MeshVertex>.stride * vertices.count)
        else { return nil }
        meshes[shape] = (buffer, vertices.count)
        return (buffer, vertices.count)
    }

    /// Encodes the visible scene into a multisampled pass.
    private func encodeScene(into commands: MTLCommandBuffer, pass: MTLRenderPassDescriptor,
                             viewAspect: Float) {
        let background = settings.background.linear
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(
            red: Double(background.x), green: Double(background.y),
            blue: Double(background.z), alpha: 1)
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        if settings.shape == .picture {
            encodePicture(encoder, viewAspect: viewAspect)
        } else {
            encodeGeometry(encoder, scene: sceneUniforms(viewAspect: viewAspect),
                           shadowPass: false)
        }
        encoder.endEncoding()
    }

    /// Draws the source picture whole, as large as the view allows, ignoring the camera. Only
    /// the mirror and flip settings, which say which way up the source is, apply to it.
    private func encodePicture(_ encoder: MTLRenderCommandEncoder, viewAspect: Float) {
        var uniforms = PictureUniforms(
            scale: SIMD2(min(aspect / viewAspect, 1), min(viewAspect / aspect, 1)),
            flipX: settings.mirror && sourceIsCamera ? 1 : 0,
            flipY: settings.flipVertical ? 1 : 0)
        encoder.setRenderPipelineState(pipelines.picture)
        encoder.setDepthStencilState(pipelines.depthState)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<PictureUniforms>.stride, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }

    // MARK: MTKViewDelegate

    /// The camera tracks the view size in `draw(in:)`, so nothing is needed here.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    /// Draws one frame and advances any camera animation.
    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let elapsed = Float(min(now - lastFrameTime, 0.1))
        lastFrameTime = now
        takeLiveFrame()
        camera.resize(to: SIMD2(Float(view.bounds.width), Float(view.bounds.height)))
        camera.update(seconds: elapsed)

        guard view.drawableSize.height > 0,
              let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commands = queue.makeCommandBuffer() else { return }
        encodePreparation(into: commands)
        encodeScene(into: commands, pass: pass,
                    viewAspect: Float(view.drawableSize.width / view.drawableSize.height))
        commands.present(drawable)
        commands.commit()

        frameCount += 1
        if now - frameCountStart >= 0.5 {
            onFrameRate?(Int((Double(frameCount) / (now - frameCountStart)).rounded()))
            frameCount = 0
            frameCountStart = now
        }
    }

    // MARK: Read-back

    /// Renders the 3D view, without any controls, into an image.
    func snapshot(width: Int, height: Int) async -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        camera.resize(to: camera.viewportSize)
        let color = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: RenderPipelines.colorFormat, width: width, height: height,
            mipmapped: false)
        color.usage = .renderTarget
        color.storageMode = .private
        let multisample = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: RenderPipelines.colorFormat, width: width, height: height,
            mipmapped: false)
        multisample.textureType = .type2DMultisample
        multisample.sampleCount = RenderPipelines.sampleCount
        multisample.usage = .renderTarget
        multisample.storageMode = .private
        let depth = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: RenderPipelines.depthFormat, width: width, height: height,
            mipmapped: false)
        depth.textureType = .type2DMultisample
        depth.sampleCount = RenderPipelines.sampleCount
        depth.usage = .renderTarget
        depth.storageMode = .private

        let rowBytes = width * 4
        guard let resolved = device.makeTexture(descriptor: color),
              let samples = device.makeTexture(descriptor: multisample),
              let depthTexture = device.makeTexture(descriptor: depth),
              let buffer = device.makeBuffer(length: rowBytes * height,
                                             options: .storageModeShared),
              let commands = queue.makeCommandBuffer() else { return nil }

        takeLiveFrame()
        encodePreparation(into: commands)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = samples
        pass.colorAttachments[0].resolveTexture = resolved
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = depthTexture
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        encodeScene(into: commands, pass: pass, viewAspect: Float(width) / Float(height))
        guard let blit = commands.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: resolved, sourceSlice: 0, sourceLevel: 0,
                  sourceOrigin: MTLOrigin(),
                  sourceSize: MTLSize(width: width, height: height, depth: 1),
                  to: buffer, destinationOffset: 0, destinationBytesPerRow: rowBytes,
                  destinationBytesPerImage: rowBytes * height)
        blit.endEncoding()
        await Self.commitAndWait(commands)

        let data = Data(bytes: buffer.contents(), count: rowBytes * height)
        guard let provider = CGDataProvider(data: data as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: rowBytes, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue
                                     | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false,
            intent: .defaultIntent)
    }

    /// Computes the current relief on the GPU for the tour planner.
    func makeHeightField() async -> HeightField? {
        let columns = columns
        let rows = rows
        var grid = gridUniforms
        guard let buffer = device.makeBuffer(
                length: MemoryLayout<Float>.stride * columns * rows, options: .storageModeShared),
              let commands = queue.makeCommandBuffer() else { return nil }
        encodePreparation(into: commands)
        guard let encoder = commands.makeComputeCommandEncoder() else { return nil }
        encoder.setComputePipelineState(pipelines.heights)
        encoder.setTexture(cells, index: 0)
        encoder.setBuffer(buffer, offset: 0, index: 0)
        encoder.setBytes(&grid, length: MemoryLayout<GridUniforms>.stride, index: 1)
        Self.dispatch(encoder, pipelines.heights, width: columns, height: rows)
        encoder.endEncoding()
        await Self.commitAndWait(commands)
        let pointer = buffer.contents().bindMemory(to: Float.self, capacity: columns * rows)
        // Enlarged shapes that are lifted, not stretched, reach up to half a shape size higher.
        let cell = Self.sceneWidth / Float(columns)
        let enlarged = settings.sizeMode != .none && settings.sizeDirection == .enlarge
        let overhang = enlarged && !settings.shape.isBar
            ? cell * Float(settings.shapeSize) * 0.5 : 0
        let heights = UnsafeBufferPointer(start: pointer, count: columns * rows)
            .map { $0 + overhang }
        return HeightField(columns: columns, rows: rows, cell: cell, heights: heights)
    }

    // MARK: Resource helpers

    /// Commits a command buffer and suspends until the GPU has finished it.
    private static func commitAndWait(_ commands: MTLCommandBuffer) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            commands.addCompletedHandler { _ in continuation.resume() }
            commands.commit()
        }
    }

    /// Dispatches a two dimensional kernel.
    private static func dispatch(_ encoder: MTLComputeCommandEncoder,
                                 _ pipeline: MTLComputePipelineState, width: Int, height: Int) {
        let groupWidth = pipeline.threadExecutionWidth
        let groupHeight = max(pipeline.maxTotalThreadsPerThreadgroup / groupWidth, 1)
        encoder.dispatchThreads(
            MTLSize(width: width, height: height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1))
    }

    /// The texture holding one averaged color per cell.
    private static func makeCellTexture(device: MTLDevice, columns: Int,
                                        rows: Int) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm, width: columns, height: rows, mipmapped: false)
        descriptor.usage = [.shaderRead, .shaderWrite]
        descriptor.storageMode = .private
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw RendererError.resourceCreationFailed
        }
        return texture
    }

    /// The depth texture the light renders into.
    private static func makeShadowMap(device: MTLDevice) throws -> MTLTexture {
        #if os(iOS)
        let size = 2048
        #else
        let size = 4096
        #endif
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: RenderPipelines.depthFormat, width: size, height: size, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw RendererError.resourceCreationFailed
        }
        return texture
    }

    /// Draws the 320 by 180 demo pattern and its mipmaps on the GPU.
    private static func makeDemoTexture(device: MTLDevice, queue: MTLCommandQueue,
                                        pipeline: MTLComputePipelineState) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm, width: 320, height: 180, mipmapped: true)
        descriptor.usage = [.shaderRead, .shaderWrite]
        guard let texture = device.makeTexture(descriptor: descriptor),
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeComputeCommandEncoder() else {
            throw RendererError.resourceCreationFailed
        }
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(texture, index: 0)
        dispatch(encoder, pipeline, width: 320, height: 180)
        encoder.endEncoding()
        guard let blit = commands.makeBlitCommandEncoder() else {
            throw RendererError.resourceCreationFailed
        }
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        commands.commit()
        return texture
    }
}
