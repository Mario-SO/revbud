import DesignSystem
import PullRequests
import Reading
import SwiftUI

struct FileRow: View {
    let file: ChangedFile
    let depth: Int
    let numbers: [Int]
    let isViewed: Bool

    @Environment(Reader.self) private var reader
    @Environment(ReadingSession.self) private var session
    @State private var isHovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 6) {
                FileIcon(path: file.path).opacity(isViewed ? 0.5 : 1)
                FileRowText(
                    name: file.name, truncation: .middle, numbers: numbers,
                    additions: file.additions, deletions: file.deletions
                )
                .foregroundStyle(.palette(isViewed ? \.secondaryText : \.text))
                Color.clear.frame(width: FileRowLayout.slot)
            }
            .font(.system(size: 12.5))
            // Under the chevrons of the folders beside it.
            .padding(.leading, FileRowLayout.chevron)
        }
        .buttonStyle(FileRowStyle(depth: depth, isHovered: isHovered))
        .accessibilityValue(status)
        .accessibilityAction(named: isViewed ? "Mark as not viewed" : "Mark as viewed") { session.toggleViewed(file) }
        .overlay(alignment: .trailing) { slot.padding(.trailing, 6) }
        .onHover { isHovered = $0 }
        .help(help)
        .carries { _ in .file(file.path) }
        .contextMenu { FileMenu(file: file, isViewed: isViewed) }
    }

    /// The check takes the place of the status, so that neither moves the rest of the row.
    @ViewBuilder
    private var slot: some View {
        if isHovered || isViewed {
            Button { session.toggleViewed(file) } label: {
                Label(isViewed ? "Mark as not viewed" : "Mark as viewed", systemImage: isViewed ? "checkmark" : "circle")
                    .labelStyle(.iconOnly)
                    .font(.system(size: isViewed ? 10 : 12, weight: isViewed ? .semibold : .regular))
                    .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                    .frame(width: FileRowLayout.slot, height: FileRowLayout.height)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(isViewed ? "Mark as not viewed" : "Mark as viewed")
        } else if let letter = file.change.letter {
            Text(letter)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(file.change.style)
                .frame(width: FileRowLayout.slot)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// What the slot shows, in words.
    private var status: String {
        [file.change == .modified ? nil : file.change.label, isViewed ? "Viewed" : nil]
            .compactMap(\.self)
            .joined(separator: ", ")
    }

    private var help: String {
        switch file.change {
        case .modified: file.path
        case .renamed: "\(file.path)\nRenamed from \(file.previousPath ?? "another file")"
        case .added, .removed: "\(file.path)\n\(file.change.label)"
        }
    }

    private func open() {
        if NSApp.currentEvent?.modifierFlags.contains(.command) == true {
            reader.split(towards: .right, showing: file.path)
        } else {
            reader.show(file.path)
        }
        reader.isInFileList = false
    }
}

private extension ChangedFile.Change {
    /// Nothing for a modified file: that is what files in a pull request are.
    var letter: String? {
        switch self {
        case .added: "A"
        case .removed: "D"
        case .renamed: "R"
        case .modified: nil
        }
    }

    var label: String {
        switch self {
        case .added: "Added"
        case .removed: "Deleted"
        case .renamed: "Renamed"
        case .modified: "Modified"
        }
    }

    var style: PaletteStyle {
        switch self {
        case .added: .palette(\.added)
        case .removed: .palette(\.removed)
        case .renamed, .modified: .palette(\.secondaryText)
        }
    }
}
