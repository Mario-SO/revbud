import DesignSystem
import Reviews
import SwiftUI

struct Composer: View {
    let draft: Markup.Draft

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CommentNumber(draft.number, isDraft: true)
                Text(draft.passage.lineLabel)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            TextField("What should change?", text: text, axis: .vertical)
                .lineLimit(4...12)
                .tint(PaletteStyle.palette(\.pen))
                .focused($isFocused)

            HStack {
                Button("Cancel") { markup.clear() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save comment") { markup.save(to: desk) }
                    .buttonStyle(.mainAction)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!draft.isWritten)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .onAppear { isFocused = true }
    }

    private var text: Binding<String> {
        Binding { markup.draft?.text ?? "" } set: { markup.draft?.text = $0 }
    }
}
