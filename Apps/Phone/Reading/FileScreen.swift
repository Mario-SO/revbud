import Appearance
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// One file, full width. Tap a line to mark it, tap another to mark up to there.
struct FileScreen: View {
    let review: Review
    let path: String

    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var highlights = SyntaxHighlights.none
    @State private var markup = Markup()

    var body: some View {
        ScrollView {
            if let file {
                let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: true)

                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(file.rows(comments: review.comments(in: file))) { row in
                        view(for: row, marks: marks)
                    }
                }
                .task(id: file) { highlights = await highlighter.highlight(file) }

                if file.hunks.isEmpty {
                    ContentUnavailableView("No lines to show", systemImage: "doc", description: Text(file.explanationWithoutLines))
                }
            } else {
                ContentUnavailableView("This file is no longer in the pull request", systemImage: "doc")
            }
        }
        .background(.palette(\.background))
        .navigationTitle(file?.name ?? "")
        .navigationSubtitle(file?.folder ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaBar(edge: .bottom) { SelectionBar(review: review) }
        .sensoryFeedback(.selection, trigger: markup.selection)
        .sheet(isPresented: isComposing) { ComposerSheet() }
        .environment(markup)
    }

    private var file: ChangedFile? { review.pullRequest.file(at: path) }

    private var isComposing: Binding<Bool> {
        Binding { markup.draft != nil } set: { if !$0 { markup.draft = nil } }
    }

    @ViewBuilder
    private func view(for row: DiffRow, marks: LineMarks) -> some View {
        switch row {
        case .gap(let gap):
            Text(gap.label)
                .font(.caption2.monospaced())
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(1)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.palette(\.raised).opacity(0.6))
        case .line(let line):
            Button { tap(line) } label: {
                LineRow(line: line, highlights: highlights, mark: marks[line])
            }
            .buttonStyle(.plain)
        case .comment(let comment):
            Button { markup.beginRewriting(comment, in: review) } label: {
                CommentNote(comment: comment, number: review.number(of: comment))
            }
            .buttonStyle(.plain)
        // Drafts are written in a sheet, and what GitHub says is only read on the Mac.
        case .draft, .pair, .discussion:
            EmptyView()
        }
    }

    /// First tap starts, second tap finishes, and a third starts again.
    private func tap(_ line: DiffLine) {
        let isWaitingForTheEnd = markup.selection.map { $0.anchor == $0.head && $0.anchor != line.id } ?? false
        let isTappedAgain = markup.selection == Selection(path: path, anchor: line.id)

        if isTappedAgain {
            markup.selection = nil
        } else {
            markup.mark(line.id, in: path, extending: isWaitingForTheEnd)
        }
    }
}
