import DesignSystem
import Reading
import Reviews
import SwiftUI

/// Where a comment is written: right under the marked lines, or at the top of what it is about.
struct Composer: View {
    let draft: Markup.Draft

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup
    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @FocusState private var isFocused: Bool
    @State private var selection: TextSelection?
    /// Whether the keyboard comes here by itself, and not with a click somewhere in the text.
    @State private var isStarting = false

    var body: some View {
        NoteRow(number: draft.number, isDraft: true, isTied: draft.passage != nil) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("What should change?", text: text, selection: $selection, axis: .vertical)
                    .textFieldStyle(.plain)
                    .tint(PaletteStyle.palette(\.pen))
                    .lineLimit(1...12)
                    .focused($isFocused)
                    .onKeyPress(keys: [.return], phases: .down, action: finish)

                // The buttons never shrink. What only explains gives way in a narrow pane.
                ViewThatFits(in: .horizontal) {
                    actions(hasPlace: true, hasHint: true)
                    actions(hasPlace: true, hasHint: false)
                    actions(hasPlace: false, hasHint: false)
                    actions(hasPlace: false, hasHint: false, saving: "Save")
                    save("Save", hasHint: false).frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 12.5))
            }
        }
        .onAppear(perform: write)
        .onChange(of: isFocused) { if isFocused, isStarting { goToEnd() } }
        .onChange(of: isInterrupted) { if !isInterrupted { write() } }
    }

    private func actions(hasPlace: Bool, hasHint: Bool, saving title: LocalizedStringKey = "Save comment") -> some View {
        HStack(spacing: 14) {
            if hasPlace {
                Text(draft.subject.label)
                    .foregroundStyle(.palette(\.secondaryText))
                    .fixedSize()
            }
            Spacer(minLength: 0)
            Button("Cancel") { session.leaveDraft() }
                .buttonStyle(.borderless)
                .fixedSize()
            save(title, hasHint: hasHint)
        }
    }

    private func save(_ title: LocalizedStringKey, hasHint: Bool) -> some View {
        Button(action: save) {
            HStack {
                Text(title)
                if hasHint { ShortcutHint("⌘↩") }
            }
        }
        .buttonStyle(.mainAction)
        .disabled(!draft.isWritten)
        .fixedSize()
    }

    /// Whether the keyboard is needed somewhere else for now.
    private var isInterrupted: Bool { session.panel != nil || session.interruption != nil || reader.isInFileList }

    /// Goes on at the end. A field that gets the keyboard selects all of its text, and the next
    /// letter would replace it.
    private func write() {
        Task {
            isStarting = !isFocused
            isFocused = true
        }
    }

    /// Only once the field has the keyboard, or it selects everything after this.
    private func goToEnd() {
        isStarting = false
        Task { selection = (markup.draft?.text).map { TextSelection(insertionPoint: $0.endIndex) } }
    }

    /// Read here and not as a shortcut of the button, which would also answer to it while a panel
    /// over the diff is using the same keys.
    private func finish(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.contains(.command) else { return .ignored }
        save()
        return .handled
    }

    private func save() { if draft.isWritten { markup.save(to: desk) } }

    private var text: Binding<String> {
        Binding { markup.draft?.text ?? "" } set: { markup.draft?.text = $0 }
    }
}
