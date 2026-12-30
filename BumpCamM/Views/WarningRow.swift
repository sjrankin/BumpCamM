import SwiftUI

/// A warning whose text can be selected and copied, with an optional button to remove it.
struct WarningRow: View {
    let message: String
    /// Removes the warning; nil for one that goes away only when its cause does.
    var dismiss: (() -> Void)?

    var body: some View {
        HStack {
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .textSelection(.enabled)
            if let dismiss {
                Spacer()
                Button("Dismiss", systemImage: "xmark.circle.fill", action: dismiss)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
