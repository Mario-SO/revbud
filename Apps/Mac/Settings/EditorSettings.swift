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
                Picker("Open files in", selection: $chosen) {
                    if chosen == nil { Text("Not chosen yet").tag(String?.none) }
                    ForEach(choices) { choice in
                        if choice == .neovim { Divider() }
                        Label { Text(choice.name) } icon: { EditorIcon(choice, size: 16) }.tag(String?.some(choice.id))
                    }
                }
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
                Text("Editor")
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
                    Text("revbud asks where a project is when you first open one of its files.")
                        .foregroundStyle(.palette(\.secondaryText))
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

/// How to get the `revbud` command. It is one line to run, because only the person may put
/// something where the terminal looks for commands.
private struct TerminalSection: View {
    @State private var isCopied = false

    private var command: String {
        let script = Bundle.main.url(forResource: "revbud", withExtension: "sh")?.path(percentEncoded: false) ?? ""
        let quoted = "'" + script.replacing("'", with: "'\\''") + "'"
        // Homebrew's folder needs no password. The other one is on every Mac.
        return FileManager.default.fileExists(atPath: "/opt/homebrew/bin")
            ? "ln -sf \(quoted) /opt/homebrew/bin/revbud"
            : "sudo mkdir -p /usr/local/bin && sudo ln -sf \(quoted) /usr/local/bin/revbud"
    }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Run this once in a terminal, to have a \(Text("revbud").monospaced()) command.")
                HStack(alignment: .top) {
                    Text(command)
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(isCopied ? "Copied" : "Copy") {
                        command.copy()
                        isCopied = true
                    }
                }
                .padding(9)
                .background(.palette(\.text).opacity(0.05), in: .rect(cornerRadius: 7))
            }
            example("revbud", "The pull request of the branch you are on")
            example("revbud 123", "Pull request 123 of this repository")
            example("revbud owner/repository#123", "Any other, or a link")
        } header: {
            Text("Terminal")
        } footer: {
            Text("Finding the pull request of a branch takes GitHub’s own command, gh.")
                .foregroundStyle(.palette(\.secondaryText))
        }
    }

    private func example(_ command: String, _ meaning: LocalizedStringKey) -> some View {
        LabeledContent {
            Text(meaning).foregroundStyle(.palette(\.secondaryText))
        } label: {
            Text(command).font(.system(size: 12, design: .monospaced))
        }
    }
}
