import DesignSystem
import PullRequests
import SwiftUI

struct PaletteRow: View {
    let choice: PaletteChoice

    var body: some View {
        switch choice.content {
        case .file(let file): FileChoiceRow(file: file, matches: choice.matches)
        case .command(let command): CommandRow(command: command, matches: choice.matches)
        }
    }
}

private struct FileChoiceRow: View {
    let file: PaletteFile
    let matches: Set<Int>

    var body: some View {
        let changed = file.file
        let nameStart = changed.folder.map { $0.count + 1 } ?? 0

        HStack(spacing: 8) {
            FileIcon(path: changed.path)
            MatchedText(changed.name, matches: matches, from: nameStart)
                .truncationMode(.middle)
                .layoutPriority(1)
            if let folder = changed.folder {
                MatchedText(folder, matches: matches, isQuiet: true)
                    .font(.system(size: 12))
                    .truncationMode(.head)
                    // Enough for the last folder, however long the name is.
                    .frame(minWidth: 64, alignment: .leading)
            }
            Spacer(minLength: 8)
            Group {
                if file.isHidden {
                    Text("Hidden")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.palette(\.secondaryText))
                }
                ChangeCount(additions: changed.additions, deletions: changed.deletions)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .opacity(file.isViewed ? 1 : 0)
                    .accessibilityLabel("Viewed")
                    .accessibilityHidden(!file.isViewed)
            }
            .fixedSize()
            .layoutPriority(2)
        }
        .font(.system(size: 13))
        .help(changed.path)
    }
}

private struct CommandRow: View {
    let command: PaletteCommand
    let matches: Set<Int>

    var body: some View {
        HStack(spacing: 8) {
            MatchedText(command.shortcut.title, matches: matches)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            if command.isChosen {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .accessibilityLabel("In use")
            }
            ShortcutKeys(shortcut: command.shortcut)
        }
        .font(.system(size: 13))
    }
}

/// A text whose found letters stand out by weight. Never by colour: `pen` is for the
/// reviewer's marks.
private struct MatchedText: View {
    let text: String
    let matches: Set<Int>
    let start: Int
    let isQuiet: Bool

    /// - Parameter start: Where this text starts in the one that was searched.
    init(_ text: String, matches: Set<Int>, from start: Int = 0, isQuiet: Bool = false) {
        self.text = text
        self.matches = matches
        self.start = start
        self.isQuiet = isQuiet
    }

    var body: some View {
        Text(marked)
            .foregroundStyle(.palette(isQuiet ? \.secondaryText : \.text))
            .lineLimit(1)
    }

    private var marked: AttributedString {
        var marked = AttributedString(text)
        guard !matches.isEmpty else { return marked }

        for (offset, index) in marked.characters.indices.enumerated() where matches.contains(start + offset) {
            let letter = index..<marked.characters.index(after: index)
            marked[letter].inlinePresentationIntent = .stronglyEmphasized
        }
        return marked
    }
}
