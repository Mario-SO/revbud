import Appearance
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// One file: a header that sticks to the top, then its lines and the comments between them.
struct FileSection: View {
    let review: Review
    let file: ChangedFile
    let pane: ReadingPane
    let lines: LineMap

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(\.syntaxHighlighter) private var highlighter
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.isPaneNarrow) private var isPaneNarrow
    @Environment(ReviewDesk.self) private var desk
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @State private var coloring = Coloring()

    var body: some View {
        let isFolded = reader.isFolded(file.path, in: pane)

        Section {
            if !isFolded { content }
        } header: {
            FileHeader(file: file, pane: pane, isFolded: isFolded, isViewed: review.hasViewed(file))
                .id(DiffPlace(path: file.path, row: nil))
                .modifier(FoldedFile(isFolded: isFolded, path: file.path, lines: lines))
                .task(id: file) { coloring = await Coloring(of: file, by: highlighter) }
                .task(id: reader.isWhole(file.path) && !isFolded) { if !isFolded { session.fill(file.path) } }
        }
    }

    @ViewBuilder
    private var content: some View {
        let hidden = session.commentsOnGitHub
        let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: true, leavingOut: hidden)
        let gutter = Gutter(for: file, style: codeStyle, isNarrow: isPaneNarrow)
        let draft = session.writingPane == pane.id ? markup.draft : nil
        let discussions = showsDiscussions ? desk.conversation?.discussions(in: file).filter(\.isInDiff) ?? [] : []

        // Named by their place here and not by `id` on each: to find one of those, the stack would
        // have to make every row before it.
        ForEach(file.rows(
            comments: review.comments(in: file).filter { !hidden.contains($0.id) }, draft: draft, discussions: discussions, isSplit: codeStyle.isSplit
        ), id: \.[in: file.path]) { row in
            view(for: row, marks: marks)
                .environment(\.gutter, gutter)
        }
        if file.hunks.isEmpty {
            Text(file.explanationWithoutLines)
                .foregroundStyle(.palette(\.secondaryText))
                .padding(20)
                .row(nil, of: file.path, in: lines)
        }
    }

    @ViewBuilder
    private func view(for row: DiffRow, marks: LineMarks) -> some View {
        switch row {
        case .gap(let gap):
            GapRow(gap: gap, path: file.path)
                .row(row.id, of: file.path, in: lines)
        case .line(let line):
            LineRow(line: line, look: look(of: line), mark: marks[line])
                .line(line.id, of: file.path, in: lines)
                .modifier(CursorLine(pane: pane, path: file.path, positions: [line.id]))
        case .pair(let pair):
            SplitRow(path: file.path, pair: pair, old: pair.old.map(look), new: pair.new.map(look), mark: marks[pair], marks: marks, lines: lines)
                .modifier(CursorLine(pane: pane, path: file.path, positions: [pair.old?.id, pair.new?.id].compactMap(\.self)))
        case .comment(let comment):
            CommentNote(comment: comment, number: markup.number(of: comment, in: review), pane: pane)
                .row(row.id, of: file.path, in: lines)
        case .draft(let draft):
            Composer(draft: draft)
                .row(row.id, of: file.path, in: lines)
        case .discussion(let discussion):
            DiscussionNote(
                discussion: discussion,
                outcome: review.comment(startingWith: discussion).flatMap { desk.secondPass?.outcomes[$0.id]?.label }
            )
            .row(row.id, of: file.path, in: lines)
        }
    }

    private func look(of line: DiffLine) -> LineLook {
        LineLook(
            highlights: coloring.highlights,
            changes: codeStyle.showsWordChanges ? coloring.wordChanges[line.id] : [],
            matches: reader.matches?.ranges(at: line.id, in: file.path) ?? []
        )
    }
}

private extension DiffRow {
    subscript(in path: String) -> DiffPlace { DiffPlace(path: path, row: id) }
}

/// All there is of a folded file is its header. Any other header sticks to the top, and says
/// nothing about where its file is.
private struct FoldedFile: ViewModifier {
    let isFolded: Bool
    let path: String
    let lines: LineMap

    func body(content: Content) -> some View {
        content.background { if isFolded { Color.clear.row(nil, of: path, in: lines) } }
    }
}

/// What takes a moment to work out about a file. Its lines are drawn plain until then.
private struct Coloring {
    var highlights = SyntaxHighlights.none
    var wordChanges = WordChanges.none

    init() {}

    @concurrent
    init(of file: ChangedFile, by highlighter: any SyntaxHighlighter) async {
        wordChanges = WordChanges(in: file)
        highlights = await highlighter.highlight(file)
    }
}

/// Shows where the keyboard is, like Vim's cursor line.
private struct CursorLine: ViewModifier {
    let pane: ReadingPane
    let path: String
    let positions: [LinePosition]

    @Environment(Reader.self) private var reader

    func body(content: Content) -> some View {
        content.overlay {
            if let cursor = pane.cursor, cursor.path == path, let position = cursor.position, positions.contains(position) {
                let isActive = reader.focusedPane === pane && !reader.isInFileList
                Rectangle()
                    .fill(.palette(\.text).opacity(isActive ? 0.08 : 0.03))
                    .overlay(alignment: .leading) {
                        Rectangle().fill(.palette(\.text).opacity(isActive ? 0.7 : 0.2)).frame(width: 2)
                    }
                    .allowsHitTesting(false)
            }
        }
    }
}
