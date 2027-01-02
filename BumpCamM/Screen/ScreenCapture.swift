#if os(macOS)
import ScreenCaptureKit

/// Streams a window or display into a mailbox.
@MainActor
final class ScreenCapture {
    /// The newest captured frame.
    let mailbox = FrameMailbox()
    /// Called when the stream ends without `stop()`. The error is nil if the content went away.
    var onStop: (((any Error)?) -> Void)?

    private let queue = DispatchSerialQueue(label: "BumpCamM.screen")
    private var stream: SCStream?
    private var receiver: ScreenFrameReceiver?
    private var size = CGSize.zero
    private var showsPointer = true
    /// Changes with every start and stop, so that an overtaken one can be recognized.
    private var generation = 0

    /// Streams `filter` at `pixelSize`, replacing any current stream. Throws if it cannot start.
    func start(filter: SCContentFilter, pixelSize: CGSize, showsPointer: Bool) async throws {
        await stop()
        generation += 1
        let current = generation
        size = pixelSize
        self.showsPointer = showsPointer
        let receiver = ScreenFrameReceiver(
            mailbox: mailbox,
            onContentSize: { [weak self] size in
                Task { @MainActor in await self?.resize(to: size, generation: current) }
            },
            onStop: { [weak self] error in
                Task { @MainActor in await self?.ended(error, generation: current) }
            })
        let stream = SCStream(filter: filter, configuration: configuration, delegate: receiver)
        try stream.addStreamOutput(receiver, type: .screen, sampleHandlerQueue: queue)
        try await stream.startCapture()
        guard current == generation else {
            try? await stream.stopCapture()
            return
        }
        self.stream = stream
        self.receiver = receiver
    }

    /// Stops streaming and discards any unread frame.
    func stop() async {
        generation += 1
        let old = stream
        stream = nil
        receiver = nil
        // Stopping a stream that has already ended throws, and there is nothing to do about it.
        try? await old?.stopCapture()
        _ = mailbox.take()
    }

    /// Draws or omits the pointer in the captured picture.
    func setShowsPointer(_ shows: Bool) async {
        showsPointer = shows
        try? await stream?.updateConfiguration(configuration)
    }

    /// The stream settings for the current size and pointer choice.
    private var configuration: SCStreamConfiguration {
        let configuration = SCStreamConfiguration()
        configuration.width = Int(size.width)
        configuration.height = Int(size.height)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.colorSpaceName = CGColorSpace.sRGB
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        configuration.queueDepth = 5
        configuration.showsCursor = showsPointer
        return configuration
    }

    /// Follows a captured window that was resized.
    private func resize(to newSize: CGSize, generation: Int) async {
        guard generation == self.generation, let stream,
              newSize.differsForCapture(from: size) else { return }
        size = newSize
        try? await stream.updateConfiguration(configuration)
    }

    /// Lets go of a stream that ended by itself.
    private func ended(_ error: (any Error)?, generation: Int) async {
        guard generation == self.generation else { return }
        await stop()
        onStop?(error)
    }
}
#endif
