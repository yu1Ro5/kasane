import Accessibility
import SwiftUI
import UIKit

struct WorkoutCopyButton: View {
    let text: String
    let label: LocalizedStringKey

    @State private var copyID: UUID?

    var body: some View {
        Button {
            guard !text.isEmpty else { return }
            UIPasteboard.general.string = text
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            copyID = UUID()
            AccessibilityNotification.Announcement("コピーしました").post()
        } label: {
            Image(systemName: copyID == nil ? "doc.on.doc" : "checkmark")
                .font(.body)
                .foregroundStyle(Color.accentColor)
                .opacity(text.isEmpty ? 0.45 : 1)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .disabled(text.isEmpty)
        .task(id: copyID) {
            guard let currentCopyID = copyID else { return }
            do {
                try await Task.sleep(for: .milliseconds(1500))
            } catch {
                return
            }
            if copyID == currentCopyID {
                copyID = nil
            }
        }
    }
}
