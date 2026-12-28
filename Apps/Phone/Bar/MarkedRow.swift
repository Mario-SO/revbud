import DesignSystem
import Reviews
import SwiftUI

/// Lines are marked: which ones, and typing instead of speaking. The microphone is beside it.
struct MarkedRow: View {
    let session: ReadingSession

    var body: some View {
        HStack(spacing: 4) {
            Button { session.unmark() } label: {
                Image(systemName: "xmark").font(.system(size: 16, weight: .medium)).frame(width: 48, height: 48).contentShape(.rect)
            }
            .accessibilityLabel("Unmark")

            if let passage = session.markedPassage {
                VStack(alignment: .leading, spacing: 1) {
                    Text(passage.lineLabel)
                        .font(.subheadline.weight(.semibold))
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.18), value: passage.lineLabel)
                    Text(passage.path.split(separator: "/").last ?? "").font(.caption).foregroundStyle(.palette(\.secondaryText)).truncationMode(.middle)
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
            Button { session.write() } label: { ToolLabel("Type") { Image(systemName: "keyboard") } }.frame(width: 58)
        }
        .foregroundStyle(.palette(\.text))
        .buttonStyle(.pressed)
        .padding(.horizontal, 7)
    }
}
