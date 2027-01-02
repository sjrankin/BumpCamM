#if os(macOS)
import SwiftUI

/// A list of other applications' windows, and of the displays, from which to choose what to
/// capture.
struct ScreenChooserView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var targets: [ScreenTarget] = []
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 0) {
            if let failure {
                ScreenPermissionView(message: failure)
            } else {
                List {
                    Section("Windows") {
                        ForEach(targets.filter(\.isWindow)) { target in
                            row(target, symbol: "macwindow")
                        }
                    }
                    Section("Displays") {
                        ForEach(targets.filter { !$0.isWindow }) { target in
                            row(target, symbol: "display")
                        }
                    }
                }
            }
            Divider()
            HStack {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    Task { await load() }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()
        }
        .frame(minWidth: 420, idealWidth: 480, minHeight: 300, idealHeight: 440)
        .task { await load() }
    }

    private func row(_ target: ScreenTarget, symbol: String) -> some View {
        Button(target.name, systemImage: symbol) {
            dismiss()
            Task { await model.show(target.selection) }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    private func load() async {
        do {
            targets = try await ScreenTarget.available()
            failure = nil
        } catch {
            failure = error.localizedDescription
        }
    }
}
#endif
