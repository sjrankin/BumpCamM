import MetalKit

/// The compiled Metal pipeline states.
struct RenderPipelines {
    static let colorFormat = MTLPixelFormat.bgra8Unorm_srgb
    static let depthFormat = MTLPixelFormat.depth32Float
    static let sampleCount = 4

    /// The source picture on a flat rectangle, for the "None" shape.
    let picture: MTLRenderPipelineState
    let shapes: MTLRenderPipelineState
    let filled: MTLRenderPipelineState
    let filledWires: MTLRenderPipelineState
    let wires: MTLRenderPipelineState
    /// Node dots on the plain wireframe: unlit, like its lines.
    let dots: MTLRenderPipelineState
    /// Node dots on the filled wireframe: dark, like its wires, so they show against the fill.
    let filledDots: MTLRenderPipelineState
    let shapeShadow: MTLRenderPipelineState
    let wireShadow: MTLRenderPipelineState
    let demo: MTLComputePipelineState
    let pixellate: MTLComputePipelineState
    let heights: MTLComputePipelineState
    let depthState: MTLDepthStencilState

    /// Compiles every pipeline from the app's default library.
    init(device: MTLDevice) throws {
        guard let library = device.makeDefaultLibrary() else {
            throw RendererError.resourceCreationFailed
        }

        /// Looks up a shader function by name.
        func function(_ name: String) throws -> MTLFunction {
            guard let function = library.makeFunction(name: name) else {
                throw RendererError.resourceCreationFailed
            }
            return function
        }

        /// Builds a multisampled color pipeline, or a depth-only shadow pipeline.
        func pipeline(_ vertex: String, _ fragment: String?) throws -> MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = try function(vertex)
            descriptor.depthAttachmentPixelFormat = Self.depthFormat
            if let fragment {
                descriptor.fragmentFunction = try function(fragment)
                descriptor.colorAttachments[0].pixelFormat = Self.colorFormat
                descriptor.rasterSampleCount = Self.sampleCount
            }
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }

        /// Builds a compute pipeline.
        func compute(_ name: String) throws -> MTLComputePipelineState {
            try device.makeComputePipelineState(function: function(name))
        }

        picture = try pipeline("pictureVertex", "pictureFragment")
        shapes = try pipeline("shapeVertex", "litFragment")
        filled = try pipeline("wireVertex", "litFragment")
        filledWires = try pipeline("wireVertex", "filledWireFragment")
        wires = try pipeline("wireVertex", "unlitFragment")
        dots = try pipeline("shapeVertex", "unlitFragment")
        filledDots = try pipeline("shapeVertex", "filledWireFragment")
        shapeShadow = try pipeline("shapeVertex", nil)
        wireShadow = try pipeline("wireVertex", nil)
        demo = try compute("demoPattern")
        pixellate = try compute("pixellate")
        heights = try compute("cellHeights")

        let depth = MTLDepthStencilDescriptor()
        depth.depthCompareFunction = .lessEqual
        depth.isDepthWriteEnabled = true
        guard let depthState = device.makeDepthStencilState(descriptor: depth) else {
            throw RendererError.resourceCreationFailed
        }
        self.depthState = depthState
    }
}
