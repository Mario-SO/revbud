import DesignSystem
import Reading
import Reviews
import SwiftUI

/// Goes to any file or runs any command by a few of its letters. ⌘P opens it on files and ⌘K on
/// commands, and it is one place: `>` goes from files to commands, and ⌫ goes back.
struct CommandPalette: View {
    /// `.files` or `.commands`.
    let startsWith: ReadingSession.Panel
    let review: Review

    @Environment(Reader.self) private var reader
    @AvailableCommands private var commands

    var body: some View {
        let shown = Set(reader.files.map(\.path))
        let files = review.pullRequest.files.map {
            PaletteFile(file: $0, isViewed: review.hasViewed($0), isHidden: !shown.contains($0.path))
        }

        OpenPalette(
            isAboutFiles: startsWith == .files,
            search: startsWith == .files
                ? PaletteSearch(files, currentPath: reader.currentFile?.path)
                : PaletteSearch(commands)
        )
        // Files and commands each start with an empty field and their own list.
        .id(startsWith)
    }
}

private struct OpenPalette: View {
    let isAboutFiles: Bool
    @State var search: PaletteSearch

    @Environment(ReadingSession.self) private var session
    @FocusState private var isFocused: Bool

    var body: some View {
        PanelOverDiff(width: 640, close: close) {
            VStack(spacing: 0) {
                field
                line
                PaletteList(search: $search) { run($0, toTheRight: NSEvent.modifierFlags.contains(.command)) }
                line
                footer
            }
        }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: isAboutFiles ? "magnifyingglass" : "chevron.right")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.palette(\.secondaryText))
                .frame(width: 18)
            TextField(isAboutFiles ? "Go to file" : "Run a command", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .foregroundStyle(.palette(\.text))
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit { runSelected() }
                .onKeyPress(phases: [.down, .repeat], action: move)
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        // With several panes open it isn't ready for the keyboard right away.
        .onAppear { Task { isFocused = true } }
    }

    private var line: some View {
        Rectangle().fill(.palette(\.text).opacity(0.08)).frame(height: 1)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if isAboutFiles {
                PaletteHint("Commands", keys: ">") { session.panel = .commands }
                Spacer()
                PaletteHint("Open to the right", keys: "⌘↩") { runSelected(toTheRight: true) }
                    .keyboardShortcut(.return, modifiers: .command)
                PaletteHint(search.line.map { "Go to line \($0)" } ?? "Show", keys: "↩") { runSelected() }
            } else {
                PaletteHint("Files", keys: "⌫") { session.panel = .files }
                Spacer()
                PaletteHint("Run", keys: "↩") { runSelected() }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
    }

    private var text: Binding<String> {
        Binding { search.text } set: { text in
            if isAboutFiles, text.hasPrefix(">") {
                session.panel = .commands
            } else if text != search.text {
                search.text = text
            }
        }
    }

    /// Up and down, with the arrows or with the letters Vim and Emacs use for it.
    private func move(_ press: KeyPress) -> KeyPress.Result {
        let isControl = press.modifiers.contains(.control)

        switch press.key {
        case .downArrow: search.select(by: 1)
        case .upArrow: search.select(by: -1)
        case "n" where isControl, "j" where isControl: search.select(by: 1)
        case "p" where isControl, "k" where isControl: search.select(by: -1)
        case .escape: close()
        // The key above Return sends the character SwiftUI keeps for the other delete key.
        case .delete, "\u{7F}":
            guard search.text.isEmpty, !isAboutFiles else { return .ignored }
            session.panel = .files
        default: return .ignored
        }
        return .handled
    }

    private func runSelected(toTheRight: Bool = false) {
        if let selected = search.selected { run(selected, toTheRight: toTheRight) }
    }

    /// Closes first, because a command may open another panel in its place.
    private func run(_ choice: PaletteChoice, toTheRight: Bool) {
        close()
        switch choice.content {
        case .file(let file): session.show(file.file, atLine: search.line, toTheRight: toTheRight)
        case .command(let command): command.run()
        }
    }

    private func close() { session.panel = nil }
}

/// What a key does here, and a button that does it.
private struct PaletteHint: View {
    let title: String
    let keys: String
    let action: () -> Void

    @State private var isHovered = false

    init(_ title: String, keys: String, action: @escaping () -> Void) {
        self.title = title
        self.keys = keys
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                    .monospacedDigit()
                KeyCaps(keys)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .onHover { isHovered = $0 }
    }
}
