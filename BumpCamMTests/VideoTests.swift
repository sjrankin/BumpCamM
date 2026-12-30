import AVFoundation
import Testing
@testable import BumpCamM

/// Tests of video playback and of keeping the last video.
@MainActor
struct VideoTests {
    /// Writes half a second of gray video, optionally marked as needing a quarter turn.
    private func makeMovie(in folder: URL, rotated: Bool) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "gray.mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 320,
            AVVideoHeightKey: 160
        ])
        if rotated {
            input.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 160, ty: 0)
        }
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ])
        writer.add(input)
        #expect(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 320, 160, kCVPixelFormatType_32BGRA, nil, &buffer)
        let pixels = try #require(buffer)
        CVPixelBufferLockBaseAddress(pixels, [])
        memset(CVPixelBufferGetBaseAddress(pixels), 128, CVPixelBufferGetDataSize(pixels))
        CVPixelBufferUnlockBaseAddress(pixels, [])
        for frame in 0..<15 {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            let time = CMTime(value: Int64(frame), timescale: 30)
            #expect(adaptor.append(pixels, withPresentationTime: time))
        }
        input.markAsFinished()
        await writer.finishWriting()
        return url
    }

    /// A new temporary folder.
    private var scratch: URL {
        URL.temporaryDirectory.appending(path: UUID().uuidString)
    }

    /// Waits for up to two seconds for a new frame.
    private func nextFrame(of video: VideoPlayback) async throws -> CVPixelBuffer? {
        for _ in 0..<200 {
            if let frame = video.takeFrame() { return frame }
            try await Task.sleep(for: .milliseconds(10))
        }
        return nil
    }

    /// Frames keep arriving after the end of the video, because it loops.
    @Test func playsInALoop() async throws {
        let folder = scratch
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = try await VideoPlayback.load(url: makeMovie(in: folder, rotated: false))
        video.resume()
        let first = try #require(try await nextFrame(of: video))
        #expect(CVPixelBufferGetWidth(first) == 320)
        try await Task.sleep(for: .seconds(1))
        _ = video.takeFrame()
        #expect(try await nextFrame(of: video) != nil)
    }

    /// Seeking while paused delivers the frame there, and suspending keeps the user's choice.
    @Test func pausesAndSeeks() async throws {
        let folder = scratch
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = try await VideoPlayback.load(url: makeMovie(in: folder, rotated: false))
        #expect(abs(video.duration - 0.5) < 0.05)
        video.resume()
        _ = try #require(try await nextFrame(of: video))
        video.togglePlayback()
        video.seek(to: 0.3)
        #expect(try await nextFrame(of: video) != nil)
        #expect(abs(video.currentTime - 0.3) < 0.1)
        video.suspend()
        video.resume()
        #expect(!video.isPlaying)
        video.skip(by: 10)
        #expect(video.currentTime == video.duration)
        video.skip(by: -10)
        #expect(video.currentTime == 0)
    }

    /// A video recorded sideways is turned upright.
    @Test func appliesRotation() async throws {
        let folder = scratch
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = try await VideoPlayback.load(url: makeMovie(in: folder, rotated: true))
        video.resume()
        let frame = try #require(try await nextFrame(of: video))
        #expect(CVPixelBufferGetWidth(frame) == 160)
        #expect(CVPixelBufferGetHeight(frame) == 320)
    }

    /// The cache holds one video, keeping its extension, and survives a failed copy.
    @Test func cachesTheLastVideo() async throws {
        let folder = scratch
        defer { try? FileManager.default.removeItem(at: folder) }
        let cache = VideoCache(folder: folder.appending(path: "cache"))
        #expect(cache.url() == nil)
        let movie = try await makeMovie(in: folder, rotated: false)
        let copy = try await cache.store(movie)
        #expect(copy.lastPathComponent == "LastVideo.mov")
        await #expect(throws: (any Error).self) {
            try await cache.store(folder.appending(path: "missing.mp4"))
        }
        #expect(cache.url()?.lastPathComponent == "LastVideo.mov")
    }
}
