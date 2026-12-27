import Appearance
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// One file: a header that sticks to the top, then its lines and the comments between them.
struct FileSection: View {
    let review: Review
    let file: ChangedFile
    let lines: LineMap

    @Environment(Markup.self) private var markup
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var highlights = SyntaxHighlights.none

    var body: some View {
        let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: true)

        Section {
            if file.hunks.isEmpty {
                Text(file.explanationWithoutLines)
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(20)
            }
            ForEach(file.rows(comments: review.comments(in: file), draft: markup.draft)) { row in
                view(for: row, marks: marks)
                    .id(DiffTarget(path: file.path, row: row.id))
            }
        } header: {
            FileHeader(file: file)
                .id(DiffTarget(path: file.path))
                .task(id: file) { highlights = await highlighter.highlight(file) }
        }
    }

    @ViewBuilder
    private func view(for row: DiffRow, marks: LineMarks) -> some View {
        switch row {
        case .gap(let context, _):
            GapRow(context: context)
        case .line(let line):
            LineRow(line: line, highlights: highlights, mark: marks[line])
                .line(line.id, of: file.path, in: lines)
        case .comment(let comment):
            CommentNote(comment: comment, number: markup.number(of: comment, in: review)) {
                markup.beginRewriting(comment, in: review)
            }
        case .draft(let draft):
            Composer(draft: draft)
        }
    }
}

private struct FileHeader: View {
    let file: ChangedFile

    @Environment(\.headerInset) private var headerInset

    var body: some View {
        HStack(spacing: 10) {
            path
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.head)
            ChangeCount(additions: file.additions, deletions: file.deletions)
            Spacer()
        }
        .padding(.leading, max(14, headerInset))
        .padding(.trailing, 14)
        .frame(height: WindowLayout.headerHeight)
        .background(.palette(\.background))
        .contextMenu {
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(file.path, forType: .string)
            }
        }
        .overlay(alignment: .bottom) { Divider() }
    }

    /// The name stands out from the folder it is in.
    private var path: Text {
        let folder = Text(file.folder.map { $0 + "/" } ?? "").foregroundStyle(.palette(\.secondaryText))
        let name = Text(file.name).foregroundStyle(.palette(\.text))
        return Text("\(folder)\(name)")
    }
}

private struct GapRow: View {
    let context: String?

    var body: some View {
        Text(context ?? " ")
            .font(.caption.monospaced())
            .foregroundStyle(.palette(\.secondaryText))
            .lineLimit(1)
            .padding(.leading, LineRow.gutter)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .background(.palette(\.raised).opacity(0.6))
    }
}
