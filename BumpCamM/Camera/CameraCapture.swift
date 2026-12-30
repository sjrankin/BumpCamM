import AVFoundation

/// Owns the capture session. The actor runs on the serial queue that AVFoundation also uses to
/// deliver frames, so blocking session calls never touch the main thread.
actor CameraCapture {
    /// The newest frame from the running camera.
    nonisolated let mailbox = FrameMailbox()

    private let queue = DispatchSerialQueue(label: "BumpCamM.camera")
    private let session = AVCaptureSession()
    private let receiver: FrameReceiver

    /// Runs the actor's work on the capture queue.
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    /// Creates an idle capture pipeline.
    init() {
        receiver = FrameReceiver(mailbox: mailbox)
    }

    /// The cameras currently attached.
    nonisolated static func devices() -> [CameraDevice] {
        var types: [AVCaptureDevice.DeviceType] = [
            .builtInWideAngleCamera, .external, .continuityCamera
        ]
        #if os(iOS)
        types.append(.builtInUltraWideCamera)
        #endif
        return AVCaptureDevice.DiscoverySession(
            deviceTypes: types, mediaType: .video, position: .unspecified
        )
        .devices
        .map { CameraDevice(id: $0.uniqueID, name: $0.localizedName) }
    }

    /// Starts streaming from the camera with `deviceID`, replacing any current one.
    /// Returns false if the camera cannot be used.
    func start(deviceID: String) -> Bool {
        stop()
        guard let device = AVCaptureDevice(uniqueID: deviceID),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(receiver, queue: queue)

        session.beginConfiguration()
        guard session.canAddInput(input), session.canAddOutput(output) else {
            session.commitConfiguration()
            return false
        }
        session.addInput(input)
        session.addOutput(output)
        if let connection = output.connection(with: .video),
           connection.isVideoMirroringSupported {
            // Mirroring is done by the pixellate shader, under the user's control.
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        session.commitConfiguration()
        receiver.rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        session.startRunning()
        return session.isRunning
    }

    /// Stops streaming and releases the camera.
    func stop() {
        if session.isRunning {
            session.stopRunning()
        }
        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.commitConfiguration()
        receiver.rotation = nil
        _ = mailbox.take()
    }
}
