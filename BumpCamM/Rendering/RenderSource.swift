import Metal

/// Where the renderer gets its pixels.
enum RenderSource {
    /// A fixed texture with mipmaps: the demo pattern or an opened image.
    case still(MTLTexture)
    /// Live frames from a camera.
    case camera(FrameMailbox)
    /// Live frames from a screen capture, which are never mirrored.
    case screen(FrameMailbox)
    /// Frames from a playing video file.
    case video(VideoPlayback)
}
