import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// The keyboard in a diff: who has it, what its keys do, and what VoiceOver says of the cursor.
struct DiffKeyboard: ViewModifier {
    let pane: ReadingPane
    @FocusState.Binding var isFocused: Bool

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(\.accessibilityVoiceOverEnabled) private var usesVoiceOver

    func body(content: Content) -> some View {
        content
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .readsKeys(when: !session.isWriting) { session.perform(key: $0) }
            .onAppear(perform: takeKeyboard)
            .onChange(of: hasKeyboard) { takeKeyboard() }
            // A popover takes the keyboard with it when it closes.
            .onReceive(NotificationCenter.default.publisher(for: NSPopover.didCloseNotification)) { _ in takeKeyboard() }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Diff")
            .onChange(of: isFocused) { _, isFocused in if isFocused { reader.focus(pane) } }
            .background { CursorReading(pane: pane, isOn: usesVoiceOver && isFocused) }
    }

    /// The focused pane has the keyboard unless something over it is being typed in.
    private var hasKeyboard: Bool {
        reader.focusedPane === pane && !reader.isInFileList && !session.isWriting && session.panel == nil && session.interruption == nil
    }

    /// Only ever takes it. Giving it up here would take it from whatever just asked for it. And it
    /// waits a moment: a field that closes still hands the keyboard to the window after this.
    private func takeKeyboard() {
        Task { if hasKeyboard { isFocused = true } }
    }
}

/// Reads out the line the cursor goes to. Apart from the diff, so that a key doesn't go through
/// every file again.
private struct CursorReading: View {
    let pane: ReadingPane
    let isOn: Bool

    @Environment(Reader.self) private var reader

    var body: some View {
        Color.clear.accessibilityHidden(true).onChange(of: pane.cursor) { if isOn { read() } }
    }

    private func read() {
        guard let cursor = pane.cursor else { return }
        let lines = reader.pullRequest.file(at: cursor.path)?.hunks.lazy.flatMap(\.lines)
        let line = lines?.first { $0.id == cursor.position }
        AccessibilityNotification.Announcement(line?.accessibilityLabel ?? cursor.path).post()
    }
}
