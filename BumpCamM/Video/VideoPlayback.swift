import AVFoundation
import Observation
import QuartzCore

/// Plays a video file in a loop and hands out its frames as a camera would.
@MainActor
@Observable
final class VideoPlayback {
    /// The length of the video in seconds.
    let duration: Double
    /// The position in seconds, updated as frames are taken.
    private(set) var currentTime = 0.0
    /// False once the user has paused. Suspending for another input leaves it unchanged.
    private(set) var isPlaying = true
    /// Videos start silent, like the camera.
    var isMuted = true {
        didSet { player.isMuted = isMuted }
    }

    @ObservationIgnored private let player: AVPlayer
    @ObservationIgnored private let output: AVPlayerItemVideoOutput
    @ObservationIgnored private var loopTask: Task<Void, Never>?
    @ObservationIgnored private var seekTask: Task<Void, Never>?
    /// The newest position asked for that the player has not been sent to yet.
    @ObservationIgnored private var seekTarget: Double?
    /// True while the user drags the scrubber, which holds the picture still.
    @ObservationIgnored private var isScrubbing = false

    /// Opens the video at `url`, paused. Throws if the file has no playable video.
    static func load(url: URL) async throws -> VideoPlayback {
        let asset = AVURLAsset(url: url)
        guard try await !asset.loadTracks(withMediaType: .video).isEmpty else {
            throw VideoError.noVideo
        }
        // The composition turns frames upright, as recorded by the camera that made them.
        let composition = try await AVVideoComposition.videoComposition(withPropertiesOf: asset)
        let item = AVPlayerItem(asset: asset)
        item.videoComposition = composition
        let duration = try await asset.load(.duration).seconds
        return VideoPlayback(item: item, duration: duration)
    }

    /// Attaches a frame output to `item` and starts watching for its end.
    private init(item: AVPlayerItem, duration: Double) {
        self.duration = duration
        // HDR video is converted to the standard range that the renderer expects.
        output = AVPlayerItemVideoOutput(outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
            ]
        ])
        item.add(output)
        player = AVPlayer(playerItem: item)
        player.isMuted = true
        player.actionAtItemEnd = .none
        #if os(iOS)
        // Leave other apps' audio playing.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        let ends = NotificationCenter.default.notifications(
            named: AVPlayerItem.didPlayToEndTimeNotification, object: item
        ).map { _ in () }
        loopTask = Task { [player] in
            for await _ in ends {
                await player.seek(to: .zero)
            }
        }
    }

    /// Ends the tasks along with the player.
    isolated deinit {
        loopTask?.cancel()
        seekTask?.cancel()
    }

    /// Starts playback, unless the user has paused.
    func resume() {
        if isPlaying && !isScrubbing {
            player.play()
        }
    }

    /// Holds the current frame while another input is shown.
    func suspend() {
        player.pause()
    }

    /// Plays or pauses at the user's request.
    func togglePlayback() {
        isPlaying.toggle()
        if isPlaying {
            resume()
        } else {
            suspend()
        }
    }

    /// Holds the picture while the scrubber is dragged, then carries on as before.
    func scrub(_ isActive: Bool) {
        isScrubbing = isActive
        if isActive {
            suspend()
        } else {
            resume()
        }
    }

    /// Jumps forward, or back for a negative value.
    func skip(by seconds: Double) {
        seek(to: currentTime + seconds)
    }

    /// Moves to a position in seconds, limited to the video. Requests made while the player is
    /// still seeking replace one another, so that dragging stays responsive.
    func seek(to seconds: Double) {
        let target = min(max(seconds, 0), duration)
        currentTime = target
        seekTarget = target
        guard seekTask == nil else { return }
        seekTask = Task {
            while let next = seekTarget {
                seekTarget = nil
                await player.seek(to: CMTime(seconds: next, preferredTimescale: 600),
                                  toleranceBefore: .zero, toleranceAfter: .zero)
            }
            seekTask = nil
        }
    }

    /// The frame due now, or nil if it was already taken.
    func takeFrame() -> CVPixelBuffer? {
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        let position = player.currentTime().seconds
        // Changes too small to see would redraw the controls for nothing.
        if seekTask == nil, position.isFinite, abs(position - currentTime) >= 0.1 {
            currentTime = min(max(position, 0), duration)
        }
        guard output.hasNewPixelBuffer(forItemTime: time) else { return nil }
        return output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil)
    }
}
