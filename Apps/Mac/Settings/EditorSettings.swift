import DesignSystem
import Reading
import SwiftUI

/// Between revbud and where the code is written: opening a line there, and coming here from a
/// terminal.
struct EditorSettings: View {
    @AppStorage(EditorPreference.chosenKey) private var chosen: String?
    @AppStorage(EditorPreference.terminalKey) private var chosenTerminal: String?
    @AppStorage(EditorPreference.checkoutsKey) private var checkouts = Checkouts()

    private let choices = EditorChoice.offered
    private let terminals = Terminal.installed

    var body: some View {
        Form {
            Section {
                EditorGrid(choices: choices, chosen: $chosen).slimScrollBar()
                if chosen == EditorChoice.neovim.id {
                    let terminal = terminals.first { $0.id == chosenTerminal } ?? EditorPreference.terminal
                    Picker("Terminal", selection: Binding { terminal.id } set: { chosenTerminal = $0 }) {
                        ForEach(terminals) { terminal in
                            Label { Text(terminal.name) } icon: { EditorIcon(terminal, size: 16) }.tag(terminal.id)
                        }
                    }
                }
                if chosen == EditorChoice.ownCommand.id { OwnCommand() }
            } header: {
                Text("Open files in")
            } footer: {
                HStack(spacing: 5) {
                    Text("Opens the line the cursor is on.")
                    KeyCaps("gf")
                    KeyCaps(ReadingCommand.openInEditor.menuShortcut?.text ?? "")
                }
                .foregroundStyle(.palette(\.secondaryText))
            }

            Section {
                ForEach(checkouts.repositories, id: \.self, content: project)
                if checkouts.repositories.isEmpty {
                    SettingLabel("None yet", "revbud asks where a project is when you first open one of its files.", symbol: "folder.badge.questionmark")
                }
            } header: {
                Text("Projects on this Mac")
            } footer: {
                Text("Files open as they are in that folder, whichever branch is checked out.")
                    .foregroundStyle(.palette(\.secondaryText))
            }

            TerminalSection()
        }
    }

    private func project(_ repository: String) -> some View {
        LabeledContent {
            QuietButton("Forget this folder", systemImage: "xmark") { checkouts[repository] = nil }
        } label: {
            Text(repository).lineLimit(1).truncationMode(.middle)
            Text((checkouts[repository] ?? "").fromHome)
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(1)
                .truncationMode(.middle)
                .help(checkouts[repository] ?? "")
        }
    }
}

/// Every editor on this Mac, by its icon.
private struct EditorGrid: View {
    let choices: [EditorChoice]
    @Binding var chosen: String?

    private var columns: Int { min(choices.count, 5) }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: columns), spacing: 8) {
            ForEach(choices) { choice in
                EditorCard(choice: choice, isChosen: choice.id == chosen) { chosen = choice.id }
            }
        }
        .padding(.vertical, 4)
        .choosing(chosen, from: choices.map(\.id), columns: columns) { chosen = $0 }
        .accessibilityLabel("Open files in")
    }
}

private struct EditorCard: View {
    let choice: EditorChoice
    let isChosen: Bool
    let choose: () -> Void

    @State private var isHovered = false

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 7) {
                EditorIcon(choice, size: 36)
                // The full name says more than fits here.
                Text(choice == .ownCommand ? "Your command" : choice.name)
                    .font(.callout)
                    .fontWeight(isChosen ? .semibold : .regular)
                    .foregroundStyle(.palette(isChosen ? \.text : \.secondaryText))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 78)
            .background(.palette(\.text).opacity(isChosen ? 0.09 : isHovered ? 0.05 : 0), in: shape)
            .contentShape(shape)
            // The ring is drawn outside of it.
            .padding(4)
            .choiceRing(choice.id, isChosen: isChosen, in: shape.inset(by: 4))
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .onHover { isHovered = $0 }
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct OwnCommand: View {
    @AppStorage(EditorPreference.commandKey) private var text = ""

    private static let examples: KeyValuePairs = [
        "Vim in Ghostty": "open -na Ghostty --args -e vim -c {line} {file}",
        "Xcode": "xed --line {line} {file}",
        "Sublime Text": "subl {file}:{line}",
        "Emacs": "emacsclient -n +{line} {file}",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Command", text: $text, prompt: Text("open -na Ghostty --args -e vim -c {line} {file}"), axis: .vertical)
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, design: .monospaced))
                .autocorrectionDisabled()
                .lineLimit(1...4)

            Text("\(Text("{file}").monospaced()), \(Text("{line}").monospaced()) and \(Text("{folder}").monospaced()) stand for what to open.")
                .font(.callout)
                .foregroundStyle(.palette(\.secondaryText))

            HStack(alignment: .firstTextBaseline) {
                Menu("Examples") {
                    ForEach(Self.examples, id: \.key) { name, example in Button(name) { text = example } }
                }
                .fixedSize()
                if !text.isEmpty, !EditorCommand(text).isUsable {
                    Text("Say where the file goes, with {file}.").foregroundStyle(.palette(\.removed))
                }
            }
        }
    }
}

/// The `revbud` command, which is installed from here.
private struct TerminalSection: View {
    @State private var standing = RevbudCommand.own.standing
    @State private var isWorking = false
    @State private var problem: LocalizedStringKey?

    var body: some View {
        Section {
            LabeledContent {
                if isWorking {
                    ProgressView().controlSize(.small)
                } else {
                    action
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    SettingLabel(title, problem == nil ? explanation : nil, symbol: "apple.terminal")
                    if let problem { Text(problem).font(.callout).foregroundStyle(.palette(\.removed)) }
                }
            }
            // It may change while Settings is behind a terminal or the Finder.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in look() }
            .onAppear(perform: look)

            examples
        } header: {
            Text("Terminal")
        } footer: {
            Text("Finding the pull request of a branch takes GitHub’s own command, gh.")
                .foregroundStyle(.palette(\.secondaryText))
        }
    }

    private var title: LocalizedStringKey {
        if case .installed = standing {
            return isWorking ? "Removing the revbud command…" : "The revbud command is installed"
        }
        return isWorking ? "Installing the revbud command…" : "Install the revbud command"
    }

    private var explanation: LocalizedStringKey? {
        switch standing {
        case .installed(let link): "It is at \(link)."
        case .taken(let link): "There is another command at \(link), which revbud leaves alone. Move it away to install this one."
        case _ where RevbudCommand.isPassing: "Move revbud to your Applications folder first, and open it from there."
        case .pointsElsewhere(let link): "The one at \(link) belongs to a copy of revbud that moved, or to another one."
        case .notInstalled: "Opens a pull request from a terminal."
        }
    }

    @ViewBuilder private var action: some View {
        switch standing {
        case .installed(let link):
            Button("Remove") { change { await RevbudCommand.own.remove(at: link) } }
        case .notInstalled, .pointsElsewhere:
            Button("Install") { change { await RevbudCommand.own.install() } }
                .disabled(RevbudCommand.isPassing)
        case .taken:
            EmptyView()
        }
    }

    private func look() {
        let now = RevbudCommand.own.standing
        if now != standing { problem = nil }
        standing = now
    }

    private func change(_ work: @escaping () async -> RevbudCommand.Ending) {
        isWorking = true
        problem = nil
        Task {
            let ending = await work()
            look()
            // When something else has the name, where it stands already says so.
            if ending == .failed { problem = "That didn’t work. The folder for commands could not be changed." }
            isWorking = false
        }
    }

    /// As a terminal shows them.
    private var examples: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 7) {
            example("revbud", "The pull request of your branch")
            example("revbud 123", "One of this repository")
            example("revbud owner/repo#123", "Any other, or a link")
        }
        .font(.system(size: 12, design: .monospaced))
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.surface), in: .rect(cornerRadius: 8, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.palette(\.text).opacity(0.1)) }
        .padding(.vertical, 4)
    }

    private func example(_ command: String, _ meaning: LocalizedStringKey) -> some View {
        GridRow {
            HStack(spacing: 8) {
                Text(verbatim: "$").foregroundStyle(.palette(\.secondaryText)).accessibilityHidden(true)
                Text(command).textSelection(.enabled)
            }
            Text(meaning).font(.system(size: 12)).foregroundStyle(.palette(\.secondaryText))
        }
    }
}
