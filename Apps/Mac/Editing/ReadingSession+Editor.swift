import AppKit
import PullRequests
import Reading

/// A line on its way to the editor.
struct CodePlace: Hashable {
    let path: String
    let line: Int
}

/// What has to be known before a line can open. It is asked once, and then it opens.
enum EditorQuestion: Hashable {
    case whichEditor(CodePlace)
    case whereIsProject(CodePlace)
    /// The chosen folder doesn't look like the project.
    case isThisIt(folder: String, CodePlace)

    /// The line that opens in the end.
    var place: CodePlace {
        switch self {
        case .whichEditor(let place), .whereIsProject(let place), .isThisIt(_, let place): place
        }
    }
}

extension ReadingSession {
    func openInEditor() {
        guard let path = reader.focusedPane.cursor?.path ?? reader.currentFile?.path else { return }
        openInEditor(path, at: reader.focusedPane.cursor?.position)
    }

    /// - Parameter position: Nil for where the file starts to change.
    func openInEditor(_ path: String, at position: LinePosition? = nil) {
        guard let file = reader.pullRequest.file(at: path) else { return }
        guard file.change != .removed else { return say("The new version doesn’t have this file any more") }
        open(CodePlace(path: path, line: file.newLine(at: position)))
    }

    func open(_ place: CodePlace) {
        let project = reader.pullRequest.link.repositoryName
        guard let choice = EditorPreference.chosen else { return ask(.whichEditor(place)) }
        if let command = choice.command, !command.isUsable { return say("Write your editor’s command in Settings first") }
        guard let folder = EditorPreference.checkouts[project], let file = EditorPreference.checkouts.file(place.path, of: project) else {
            return ask(.whereIsProject(place))
        }
        panel = nil

        switch choice {
        case .editor(let editor):
            guard let link = editor.link(to: file, line: place.line), NSWorkspace.shared.open(link) else {
                return say("\(editor.name) isn’t here any more. Choose another editor in Settings.")
            }
        case .neovim, .ownCommand:
            Task {
                do {
                    try await choice.command?.run(file: file, line: place.line, folder: folder)
                } catch {
                    say(choice == .neovim ? "Neovim didn’t open. Check its terminal in Settings." : "Your editor’s command failed. Check it in Settings.")
                }
            }
        }
    }

    private func ask(_ question: EditorQuestion) { panel = .editor(question) }

    /// Takes the folder someone chose for this project, if it is one.
    func use(_ url: URL, for place: CodePlace) {
        let project = reader.pullRequest.link.repositoryName
        let folder = url.path(percentEncoded: false)
        let git = url.appending(path: ".git")
        // In a worktree `.git` is a file that points into another folder, and is taken at its word.
        let isWorktree = (try? git.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
        let config = try? String(contentsOf: git.appending(path: "config"), encoding: .utf8)

        if isWorktree || config.map({ Checkouts.isCheckout($0, of: project) }) == true {
            use(folder: folder, for: place)
        } else {
            ask(.isThisIt(folder: folder, place))
        }
    }

    func use(folder: String, for place: CodePlace) {
        EditorPreference.checkouts[reader.pullRequest.link.repositoryName] = folder
        open(place)
    }
}
