import Appearance
import DesignSystem
import SwiftUI

/// The grid the rows are on. Every level goes in by the width of a chevron, so that an icon is
/// under the icon of the folder it is in. A narrow sidebar gives that up to have room for names.
nonisolated enum FileRowLayout {
    static let height: CGFloat = 26
    static let inset: CGFloat = 8
    static let chevron: CGFloat = 12
    static let narrowStep: CGFloat = 7
    static let narrowWidth: CGFloat = 230
    /// At the end of a row, for its status or its check.
    static let slot: CGFloat = 16

    static let folding = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.17)
}

extension EnvironmentValues {
    /// The row of the file being read.
    @Entry var isCurrentRow = false
    /// The row the keyboard is on.
    @Entry var isHighlightedRow = false
    /// How far each level goes in.
    @Entry var rowStep = FileRowLayout.chevron
}

/// What every row looks like: lines that lead back to its folders, and the background that says
/// whether it is the current one, under the pointer or under the keyboard.
struct FileRowStyle: ButtonStyle {
    let depth: Int
    let isHovered: Bool

    @Environment(\.isCurrentRow) private var isCurrent
    @Environment(\.isHighlightedRow) private var isHighlighted
    @Environment(\.rowStep) private var step

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.leading, FileRowLayout.inset + CGFloat(depth) * step)
            .padding(.trailing, 6)
            .frame(height: FileRowLayout.height)
            .background {
                ZStack {
                    if isCurrent { RaisedCapsule() }
                    Capsule().fill(.palette(\.text).opacity(configuration.isPressed ? 0.1 : isHovered && !isCurrent ? 0.05 : 0))
                    if isHighlighted { Capsule().strokeBorder(.palette(\.text).opacity(0.55), lineWidth: 1.5) }
                }
                .padding(.vertical, 0.5)
            }
            .background(alignment: .leading) { IndentGuides(depth: depth) }
            .contentShape(.rect)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

private struct IndentGuides: View {
    let depth: Int

    @Environment(\.rowStep) private var step

    var body: some View {
        HStack(spacing: step - 1) {
            ForEach(0..<depth, id: \.self) { _ in
                Rectangle().fill(.palette(\.text).opacity(0.08)).frame(width: 1)
            }
        }
        .padding(.leading, FileRowLayout.inset + 4)
    }
}

/// The selection: lifted off the surface like the pane is, and never coloured.
private struct RaisedCapsule: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Capsule()
            .fill(.palette(\.raised))
            .strokeBorder(.palette(\.text).opacity(palette.isDark ? 0.10 : 0.07))
            .shadow(color: .black.opacity(palette.isDark ? 0.3 : 0.12), radius: 2.5, y: 1)
    }
}

/// A row's name, and beside it as much as there is room for. The name comes first: the line
/// counts go when it would be cut, then all comment numbers but two, then all but one.
struct FileRowText: View {
    let name: String
    let truncation: Text.TruncationMode
    let numbers: [Int]
    let additions: Int
    let deletions: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                text.fixedSize()
                Spacer(minLength: 6)
                CommentNumbers(numbers: numbers, limit: 3)
                ChangeCount(additions: additions, deletions: deletions)
            }
            HStack(spacing: 6) {
                text.fixedSize()
                Spacer(minLength: 0)
                CommentNumbers(numbers: numbers, limit: 3)
            }
            cut(besides: 2)
            cut(besides: 1)
        }
    }

    private func cut(besides limit: Int) -> some View {
        HStack(spacing: 6) {
            text
                .truncationMode(truncation)
                .frame(minWidth: 0, idealWidth: 76, maxWidth: .infinity, alignment: .leading)
            CommentNumbers(numbers: numbers, limit: limit)
        }
    }

    private var text: some View { Text(name).lineLimit(1) }
}

private struct CommentNumbers: View {
    let numbers: [Int]
    let limit: Int

    var body: some View {
        if !numbers.isEmpty {
            HStack(spacing: 3) {
                ForEach(numbers.prefix(limit), id: \.self) { CommentNumber($0) }
                if numbers.count > limit {
                    // Not "+2", which would look like added lines.
                    Text("…")
                        .foregroundStyle(.palette(\.secondaryText))
                        .accessibilityLabel("^[\(numbers.count - limit) more comment](inflect: true)")
                }
            }
            .fixedSize()
        }
    }
}
