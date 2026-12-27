import DesignSystem
import Reviews
import SwiftUI

/// Where a comment is written, right under the marked lines.
struct Composer: View {
    let draft: Markup.Draft

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup
    @FocusState private var isFocused: Bool

    var body: some View {
        NoteRow(number: draft.number, isDraft: true) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("What should change?", text: text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .tint(PaletteStyle.palette(\.pen))
                    .lineLimit(1...12)
                    .focused($isFocused)

                HStack(spacing: 14) {
                    Text(draft.passage.lineLabel)
                        .foregroundStyle(.palette(\.secondaryText))
                    Spacer()
                    Button("Cancel") { markup.clear() }
                        .buttonStyle(.borderless)
                        .keyboardShortcut(.cancelAction)
                    Button { markup.save(to: desk) } label: {
                        HStack { Text("Save comment"); ShortcutHint("⌘↩") }
                    }
                    .buttonStyle(.mainAction)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!draft.isWritten)
                }
                .font(.system(size: 12.5))
            }
        }
        .onAppear { isFocused = true }
    }

    private var text: Binding<String> {
        Binding { markup.draft?.text ?? "" } set: { markup.draft?.text = $0 }
    }
}
