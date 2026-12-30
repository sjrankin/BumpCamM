import SwiftUI

/// Floating playback controls for a video.
struct VideoControlBar: View {
    let video: VideoPlayback

    /// How far the skip buttons jump.
    private static let skipSeconds = 10.0

    var body: some View {
        HStack {
            Button("Back 10 Seconds", systemImage: "gobackward.10") {
                video.skip(by: -Self.skipSeconds)
            }
            Button(video.isPlaying ? "Pause" : "Play",
                   systemImage: video.isPlaying ? "pause.fill" : "play.fill") {
                video.togglePlayback()
            }
            .keyboardShortcut(.space, modifiers: [])
            Button("Forward 10 Seconds", systemImage: "goforward.10") {
                video.skip(by: Self.skipSeconds)
            }
            VideoTimeLabel(seconds: video.currentTime)
            Slider(value: Binding(
                get: { video.currentTime },
                set: { video.seek(to: $0) }
            ), in: 0...max(video.duration, 0.1)) {
                Text("Position")
            } onEditingChanged: { isEditing in
                video.scrub(isEditing)
            }
            .labelsHidden()
            VideoTimeLabel(seconds: video.duration)
            Button(video.isMuted ? "Unmute" : "Mute",
                   systemImage: video.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill") {
                video.isMuted.toggle()
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .tint(.primary)
        .imageScale(.large)
        .padding()
        .glassEffect()
        .frame(maxWidth: 640)
        .padding()
    }
}
