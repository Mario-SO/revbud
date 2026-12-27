import Appearance
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// One file. Draw down the page with Apple Pencil or drag with a trackpad to mark lines. A
/// finger scrolls, and taps mark a start and an end.
struct FileView: View {
    let review: Review
    let file: ChangedFile

    @Environment(Markup.self) private var markup
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var highlights = SyntaxHighlights.none
    @State private var lines = LineMap()

    var body: some View {
        let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: false)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(file.rows()) { row in view(for: row, marks: marks) }
            }
            .tracksLines()
            .gesture(PrecisePointerDrag(onChange: mark, onEnd: { markup.beginComment(in: review) }))

            if file.hunks.isEmpty {
                ContentUnavailableView("No lines to show", systemImage: "doc", description: Text(file.explanationWithoutLines))
            }
        }
        .background(.palette(\.background))
        .task(id: file) { highlights = await highlighter.highlight(file) }
    }

    @ViewBuilder
    private func view(for row: DiffRow, marks: LineMarks) -> some View {
        switch row {
        case .gap(let gap):
            Text(gap.label)
                .font(.caption.monospaced())
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(1)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.palette(\.raised).opacity(0.6))
        case .line(let line):
            LineRow(line: line, highlights: highlights, mark: marks[line], number: number(under: line))
                .line(line.id, of: file.path, in: lines)
                .onTapGesture { tap(line) }
        case .comment, .draft, .pair, .discussion:
            EmptyView()
        }
    }

    private func mark(from start: CGPoint, to end: CGPoint) {
        guard
            let first = lines.place(at: start.y, in: file.path),
            let last = lines.place(at: end.y, in: file.path)
        else { return }

        markup.selection = Selection(path: file.path, anchor: first.position, head: last.position)
    }

    private func tap(_ line: DiffLine) {
        let isWaitingForTheEnd = markup.selection.map { $0.anchor == $0.head && $0.anchor != line.id } ?? false
        markup.mark(line.id, in: file.path, extending: isWaitingForTheEnd)
    }

    /// The comment that ends on this line, shown at its edge and written out in the margin.
    private func number(under line: DiffLine) -> Int? {
        review.comments(in: file).first { $0.passage?.lastPosition == line.id }.map { markup.number(of: $0, in: review) }
    }
}
