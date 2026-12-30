import AVFoundation

/// Receives video frames on the capture queue, keeps them upright and posts them to a mailbox.
nonisolated final class FrameReceiver: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate,
                                       @unchecked Sendable {
    private let mailbox: FrameMailbox
    /// Only touched on the capture queue.
    var rotation: AVCaptureDevice.RotationCoordinator?

    /// Creates a receiver that posts frames to `mailbox`.
    init(mailbox: FrameMailbox) {
        self.mailbox = mailbox
    }

    /// Posts each frame, updating the connection's rotation when the device is turned.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        if let angle = rotation?.videoRotationAngleForHorizonLevelCapture,
           connection.videoRotationAngle != angle,
           connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        mailbox.post(CameraFrame(pixelBuffer: pixelBuffer))
    }
}
