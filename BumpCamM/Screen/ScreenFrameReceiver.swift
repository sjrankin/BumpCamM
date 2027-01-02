#if os(macOS)
import ScreenCaptureKit

/// Receives a stream's frames on its own queue and posts them to a mailbox. It also reports
/// when the captured content changes size and when the stream ends.
nonisolated final class ScreenFrameReceiver: NSObject, SCStreamOutput, SCStreamDelegate, Sendable {
    private let mailbox: FrameMailbox
    private let onContentSize: @Sendable (CGSize) -> Void
    private let onStop: @Sendable ((any Error)?) -> Void

    /// Creates a receiver that posts frames to `mailbox`.
    init(mailbox: FrameMailbox,
         onContentSize: @escaping @Sendable (CGSize) -> Void,
         onStop: @escaping @Sendable ((any Error)?) -> Void) {
        self.mailbox = mailbox
        self.onContentSize = onContentSize
        self.onStop = onStop
    }

    /// Posts each complete frame. Nothing arrives while the content is unchanged.
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .screen,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(
                sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let info = attachments.first,
              let rawStatus = info[.status] as? Int,
              let status = SCFrameStatus(rawValue: rawStatus) else { return }
        if status == .stopped {
            onStop(nil)
            return
        }
        guard status == .complete,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        mailbox.post(CameraFrame(pixelBuffer: pixelBuffer))
        if let size = Self.contentSize(from: info),
           size.differsForCapture(from: CGSize(width: CVPixelBufferGetWidth(pixelBuffer),
                                               height: CVPixelBufferGetHeight(pixelBuffer))) {
            onContentSize(size)
        }
    }

    /// Reports a stream that ended on its own or was stopped from the menu bar.
    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        onStop(error)
    }

    /// The size in pixels at which the content would now be captured whole and unpadded.
    private static func contentSize(from info: [SCStreamFrameInfo: Any]) -> CGSize? {
        guard let value = info[.contentRect],
              // A Core Foundation dictionary can only be cast by force.
              let rect = CGRect(dictionaryRepresentation: value as! CFDictionary),
              let contentScale = info[.contentScale] as? CGFloat, contentScale > 0,
              let scaleFactor = info[.scaleFactor] as? CGFloat,
              rect.width > 0, rect.height > 0 else { return nil }
        let points = CGSize(width: rect.width / contentScale, height: rect.height / contentScale)
        return points.capturePixels(scale: scaleFactor)
    }
}
#endif
