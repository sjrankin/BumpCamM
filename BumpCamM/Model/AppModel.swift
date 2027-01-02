import AVFoundation
import Observation
#if os(macOS)
import ScreenCaptureKit
#endif
import SwiftUI
import UniformTypeIdentifiers

/// The state of the whole app: settings, input source, camera, renderer and dialogs.
@MainActor
@Observable
final class AppModel {
    /// The user's settings. Changes are applied to the renderer and saved.
    var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            renderer.settings = settings
            store.save(settings)
            #if os(macOS)
            if settings.showsPointer != oldValue.showsPointer {
                Task { await screenCapture.setShowsPointer(settings.showsPointer) }
            }
            #endif
        }
    }

    private(set) var sources: [InputSource] = [.demo]
    private(set) var selectedSourceID = InputSource.demo.id
    private(set) var framesPerSecond = 0
    private(set) var cameraWarning: String?
    /// The last problem to report. It stays until dismissed or another input is shown.
    private(set) var notice: String?

    #if os(macOS)
    var showsControls = true
    #else
    /// Closed at launch: on a phone the inspector is a sheet that would hide the picture.
    var showsControls = false
    #endif
    var showsImporter = false
    /// The kinds of file the open dialog accepts.
    private(set) var importTypes: [UTType] = [.image, .movie]
    var showsExporter = false
    /// True while the list of windows and displays to capture is up.
    var showsScreenChooser = false
    var exportDocument: ImageExportDocument?

    @ObservationIgnored let renderer = Renderer()
    @ObservationIgnored let options: LaunchOptions
    /// Size in pixels of the 3D view, used for saved images.
    @ObservationIgnored var viewPixelSize = CGSize(width: 1280, height: 800)

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private let cache = ImageCache()
    @ObservationIgnored private let capture = CameraCapture()
    @ObservationIgnored private var imageTexture: MTLTexture?
    @ObservationIgnored private var imageName = ""
    @ObservationIgnored private let videoCache = VideoCache()
    private var video: VideoPlayback?
    @ObservationIgnored private var videoName = ""
    #if os(macOS)
    @ObservationIgnored private let screenCapture = ScreenCapture()
    /// The last thing chosen to capture, kept so that it can be selected again.
    @ObservationIgnored private var screenSelection: ScreenSelection?
    #endif
    @ObservationIgnored private var activeCamera: CameraDevice?
    @ObservationIgnored private var cameraTask: Task<Void, Never>?
    @ObservationIgnored private var tourTask: Task<Void, Never>?
    @ObservationIgnored private var hasStarted = false

    /// Loads saved settings and applies command line overrides.
    init(store: SettingsStore = SettingsStore(), options: LaunchOptions = LaunchOptions()) {
        self.store = store
        self.options = options
        var settings = store.load()
        options.apply(to: &settings)
        self.settings = settings
        renderer.settings = settings
        renderer.onFrameRate = { [weak self] rate in
            self?.framesPerSecond = rate
        }
        #if os(macOS)
        screenCapture.onStop = { [weak self] error in
            self?.screenCaptureEnded(error)
        }
        #endif
    }

    // MARK: Startup

    /// Opens the initial source, then watches for cameras until the view goes away.
    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        var openedFromCommandLine = false
        if let path = options.mediaPath {
            openedFromCommandLine = await openMedia(at: URL(filePath: path), remember: false)
            if openedFromCommandLine, let orbit = options.orbit {
                renderer.camera.setOrbit(yawDegrees: orbit.yaw, pitchDegrees: orbit.pitch)
            }
        }
        if !openedFromCommandLine {
            showDemo()
            await restoreSavedSource()
        }
        if options.shotPath != nil {
            Task { await takeCommandLineShot() }
        }
        // As in a command line test run, cameras must not replace a file asked for.
        if !openedFromCommandLine {
            await watchCameras()
        }
    }

    /// Reopens the image, video or camera used last time.
    private func restoreSavedSource() async {
        refreshSources()
        switch settings.sourceKind {
        case .demo, .screen:
            // A capture is permitted only by choosing it, so it cannot be reopened.
            break
        case .image:
            if let data = cache.load() {
                await openImage(data: data, name: settings.imageName, remember: false)
            }
        case .video:
            if let url = videoCache.url() {
                await openVideo(at: url, name: settings.videoName, remember: false)
            }
        case .camera:
            if let device = CameraCapture.devices().first {
                await startCamera(device)
            }
        }
    }

    /// Refreshes the input list as cameras are connected and disconnected.
    private func watchCameras() async {
        async let connected: Void = watch(AVCaptureDevice.wasConnectedNotification)
        async let disconnected: Void = watch(AVCaptureDevice.wasDisconnectedNotification)
        _ = await (connected, disconnected)
    }

    /// Responds to every notification called `name`.
    private func watch(_ name: Notification.Name) async {
        for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
            await camerasChanged()
        }
    }

    /// Starts the first camera if one was wanted, and drops a camera that was unplugged.
    private func camerasChanged() async {
        let devices = CameraCapture.devices()
        if let activeCamera, !devices.contains(activeCamera) {
            await stopLiveInput()
            showDemo()
        }
        refreshSources()
        if activeCamera == nil, settings.sourceKind == .camera, let device = devices.first {
            await startCamera(device)
        }
    }

    // MARK: Sources

    /// Switches to the source chosen in the picker and remembers its kind.
    func select(sourceID: String) async {
        guard sourceID != selectedSourceID,
              let source = sources.first(where: { $0.id == sourceID }) else { return }
        notice = nil
        switch source {
        case .demo:
            await stopLiveInput()
            showDemo()
            settings.sourceKind = .demo
        case .image:
            guard let imageTexture else { return }
            await stopLiveInput()
            renderer.show(still: imageTexture)
            selectedSourceID = sourceID
            settings.sourceKind = .image
        case .video:
            guard let video else { return }
            await stopLiveInput()
            show(video)
            settings.sourceKind = .video
        case .camera(let device):
            settings.sourceKind = .camera
            await startCamera(device)
        case .screen:
            #if os(macOS)
            guard let screenSelection else { return }
            await show(screenSelection)
            #endif
        }
    }

    /// Shows the demo pattern.
    private func showDemo() {
        renderer.showDemo()
        selectedSourceID = InputSource.demo.id
        refreshSources()
    }

    /// Rebuilds the list shown in the input picker.
    private func refreshSources() {
        var list: [InputSource] = [.demo]
        if imageTexture != nil {
            list.append(.image(name: imageName))
        }
        if video != nil {
            list.append(.video(name: videoName))
        }
        list += CameraCapture.devices().map(InputSource.camera)
        #if os(macOS)
        if let screenSelection {
            list.append(.screen(name: screenSelection.name))
        }
        #endif
        sources = list
    }

    // MARK: Images and videos

    /// Presents the open dialog for files of the given types.
    func chooseFile(of types: [UTType]) {
        importTypes = types
        showsImporter = true
    }

    /// Reads and shows an image or video file. Returns false, with a notice, if it cannot be
    /// opened.
    @discardableResult
    func openMedia(at url: URL, remember: Bool = true) async -> Bool {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) == true {
            return await openVideo(at: url, name: url.lastPathComponent, remember: remember)
        }
        guard let data = await Self.read(url) else {
            show(notice: "Could not open \(url.lastPathComponent)")
            return false
        }
        return await openImage(data: data, name: url.lastPathComponent, remember: remember)
    }

    /// Decodes and shows image data, optionally keeping it for the next launch.
    @discardableResult
    func openImage(data: Data, name: String, remember: Bool = true) async -> Bool {
        guard let image = await CGImage.oriented(from: data),
              let texture = renderer.makeTexture(from: image) else {
            show(notice: "Could not open \(name)")
            return false
        }
        await stopLiveInput()
        imageTexture = texture
        imageName = name
        renderer.show(still: texture)
        selectedSourceID = InputSource.image(name: name).id
        refreshSources()
        if remember {
            notice = nil
            do {
                try cache.store(data)
                settings.imageName = name
                settings.sourceKind = .image
            } catch {
                show(notice: "The image will not be restored at the next launch.")
            }
        }
        return true
    }

    /// Loads and plays a video, optionally keeping a copy for the next launch.
    @discardableResult
    func openVideo(at url: URL, name: String, remember: Bool = true) async -> Bool {
        let playback: VideoPlayback
        do {
            // Load the original first, so that a bad file does not replace the cached video.
            let original = try await VideoPlayback.load(url: url)
            if remember {
                let copy = try await videoCache.store(url)
                playback = try await VideoPlayback.load(url: copy)
            } else {
                playback = original
            }
        } catch {
            show(notice: "Could not open \(name): \(error.localizedDescription)")
            return false
        }
        await stopLiveInput()
        video = playback
        videoName = name
        show(playback)
        if remember {
            notice = nil
            settings.videoName = name
            settings.sourceKind = .video
        }
        return true
    }

    /// Feeds a video's frames to the renderer.
    private func show(_ video: VideoPlayback) {
        renderer.show(video: video)
        video.resume()
        selectedSourceID = InputSource.video(name: videoName).id
        refreshSources()
    }

    /// Resumes a video that the system paused while the app was in the background.
    func becameActive() {
        shownVideo?.resume()
    }

    /// The video being shown, or nil for every other input. It drives the playback controls.
    var shownVideo: VideoPlayback? {
        selectedSourceID == InputSource.video(name: videoName).id ? video : nil
    }

    /// Opens the first usable image or video dropped on the window.
    func open(dropped items: [DroppedMedia]) async {
        for item in items where await open(item) {
            return
        }
    }

    /// Opens one dropped or picked item, discarding any temporary copy.
    @discardableResult
    func open(_ item: DroppedMedia) async -> Bool {
        switch item.content {
        case .image(let data):
            return await openImage(data: data, name: item.name)
        case .video(let url):
            defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            return await openVideo(at: url, name: item.name)
        }
    }

    /// Reads a file off the main actor.
    @concurrent
    private static func read(_ url: URL) async -> Data? {
        try? Data(contentsOf: url)
    }

    // MARK: Screen capture

    #if os(macOS)
    /// True while the input is a screen capture. It drives the capture controls.
    var isCapturingScreen: Bool { selectedSourceID == InputSource.screen(name: "").id }

    /// Presents the list of windows and displays.
    func chooseScreen() {
        showsScreenChooser = true
    }

    /// Ends the capture and forgets what was captured.
    func stopScreenCapture() async {
        await stopLiveInput()
        screenSelection = nil
        showDemo()
        settings.sourceKind = .demo
    }

    /// Streams what was chosen into the renderer.
    func show(_ selection: ScreenSelection) async {
        await stopLiveInput()
        notice = nil
        screenSelection = selection
        selectedSourceID = InputSource.screen(name: selection.name).id
        settings.sourceKind = .screen
        refreshSources()
        renderer.show(screen: screenCapture.mailbox)
        do {
            try await screenCapture.start(filter: selection.filter, pixelSize: selection.pixelSize,
                                          showsPointer: settings.showsPointer)
        } catch {
            screenSelection = nil
            showDemo()
            show(notice: "Could not capture \(selection.name): \(error.localizedDescription)")
        }
    }

    /// Returns to the demo when the captured content closes or capture is stopped elsewhere.
    private func screenCaptureEnded(_ error: (any Error)?) {
        guard isCapturingScreen else { return }
        let name = screenSelection?.name ?? "the screen"
        screenSelection = nil
        showDemo()
        if (error as? SCStreamError)?.code != .userStopped {
            show(notice: "The capture of \(name) ended.")
        }
    }
    #endif

    // MARK: Camera

    /// Asks for permission and streams from `device`, retrying until frames arrive.
    private func startCamera(_ device: CameraDevice) async {
        await stopLiveInput()
        activeCamera = device
        selectedSourceID = InputSource.camera(device).id
        refreshSources()
        renderer.show(camera: capture.mailbox)
        cameraTask = Task { [weak self, capture, renderer] in
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                self?.cameraWarning = Self.permissionMessage
                return
            }
            var isRunning = await capture.start(deviceID: device.id)
            // Starting a session blocks, so retry sparingly.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                if Task.isCancelled { return }
                if renderer.hasCameraFrame {
                    self?.cameraWarning = nil
                    return
                }
                self?.cameraWarning = Self.permissionMessage
                if !isRunning {
                    isRunning = await capture.start(deviceID: device.id)
                }
            }
        }
    }

    /// Pauses any video, and stops the camera and any pending retries.
    private func stopLiveInput() async {
        video?.suspend()
        cameraTask?.cancel()
        cameraTask = nil
        cameraWarning = nil
        #if os(macOS)
        await screenCapture.stop()
        #endif
        guard activeCamera != nil else { return }
        activeCamera = nil
        await capture.stop()
    }

    /// Explains how to allow camera access.
    private static var permissionMessage: String {
        #if os(macOS)
        "The camera did not start. Allow camera access for this app in System Settings > "
            + "Privacy & Security > Camera, then reselect the camera."
        #else
        "The camera did not start. Allow camera access in Settings > Apps > BumpCamM, "
            + "then reselect the camera."
        #endif
    }

    // MARK: View

    /// Shows a message under the input picker.
    private func show(notice text: String) {
        notice = text
    }

    /// Removes the message under the input picker.
    func dismissNotice() {
        notice = nil
    }

    /// False for the unaltered picture, which has no 3D view to move around.
    var hasScene: Bool { settings.shape != .picture }

    /// Glides back to the original framing.
    func resetView() {
        tourTask?.cancel()
        renderer.camera.resetViewAnimated()
    }

    /// Plans a flight over the current picture and starts it.
    func startTour() {
        tourTask?.cancel()
        tourTask = Task { [renderer] in
            guard let field = await renderer.makeHeightField() else { return }
            let route = await TourRoute.planned(over: field)
            if !Task.isCancelled {
                renderer.camera.startTour(route)
            }
        }
    }

    // MARK: Saving

    /// Renders the 3D view and presents the save dialog.
    func saveImage() async {
        guard let image = await snapshot() else {
            show(notice: "Could not render the picture.")
            return
        }
        exportDocument = ImageExportDocument(image: image)
        showsExporter = true
    }

    /// Reports the outcome of the save dialog.
    func finishedExport(_ result: Result<URL, any Error>) {
        if case .failure(let error) = result {
            show(notice: "Could not save: \(error.localizedDescription)")
        }
        exportDocument = nil
    }

    /// The 3D view at its current pixel size.
    private func snapshot() async -> CGImage? {
        await renderer.snapshot(width: Int(viewPixelSize.width), height: Int(viewPixelSize.height))
    }

    /// Handles `--shot`: waits, saves the picture and, on the Mac, quits.
    private func takeCommandLineShot() async {
        guard let path = options.shotPath else { return }
        try? await Task.sleep(for: .seconds(options.delay))
        let url = URL(filePath: path, relativeTo: .documentsDirectory)
        var image = await snapshot()
        #if os(macOS)
        if options.shotIncludesUI {
            image = await CGImage.ofMainWindow()
        }
        #endif
        let type: UTType = ["jpg", "jpeg"].contains(url.pathExtension.lowercased()) ? .jpeg : .png
        do {
            guard let data = image?.encoded(as: type) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: url)
        } catch {
            FileHandle.standardError.write(Data("Could not save screenshot: \(error)\n".utf8))
        }
        #if os(macOS)
        NSApplication.shared.terminate(nil)
        #endif
    }
}
