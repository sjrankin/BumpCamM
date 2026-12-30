import SwiftUI

/// The frames-per-second read-out in the upper-left corner.
struct FrameRateLabel: View {
    let framesPerSecond: Int

    var body: some View {
        Text("\(framesPerSecond) FPS")
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.8))
            .shadow(color: .black, radius: 1)
            .shadow(color: .black, radius: 1)
            .padding(.horizontal)
            .allowsHitTesting(false)
    }
}
