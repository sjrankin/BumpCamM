import SwiftUI

/// A position in a video as minutes and seconds.
struct VideoTimeLabel: View {
    let seconds: Double

    var body: some View {
        // Rounded down, so that the end time is not shown before the end.
        Text(Duration.seconds(seconds), format: .time(pattern: .minuteSecond(
            padMinuteToLength: 0, roundFractionalSeconds: .down)))
            .monospacedDigit()
            .font(.caption)
    }
}
