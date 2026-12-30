import SwiftUI

/// A labeled slider with a numeric read-out whose value snaps to `step`.
struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: Binding(
                    get: { value },
                    set: { value = ($0 / step).rounded() * step }
                ), in: range) {
                    Text(title)
                }
                .labelsHidden()
                Text(value, format: .number.precision(.fractionLength(1...2)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }
}
