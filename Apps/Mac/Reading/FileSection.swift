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
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var coloring = Coloring()

    var body: some View {
        let isFolded = reader.isFolded(file.path, in: pane)

        Section {
            if !isFolded { FileContent(review: review, file: file, pane: pane, lines: lines, coloring: coloring) }
        } header: {
            FileHeader(file: file, pane: pane, isFolded: isFolded, isViewed: review.hasViewed(file))
                .id(DiffPlace(path: file.path, row: nil))
                .modifier(FoldedFile(isFolded: isFolded, path: file.path, lines: lines))
                .task(id: file) { coloring = await Coloring(of: file, by: highlighter) }
                .task(id: reader.isWhole(file.path) && !isFolded) { if !isFolded { session.fill(file.path) } }
        }
    }
}

/// Gathers what the rows of a file show. Marks and comments change far more often than the rows do,
/// so the rows are made elsewhere and only told how to look.
private struct FileContent: View {
    let review: Review
    let file: ChangedFile
    let pane: ReadingPane
    let lines: LineMap
    let coloring: Coloring

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.isPaneNarrow) private var isPaneNarrow
    @Environment(ReviewDesk.self) private var desk
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true

    var body: some View {
        let hidden = session.commentsOnGitHub
        let comments = review.comments(in: file).filter { !hidden.contains($0.id) }
        let discussions = showsDiscussions ? desk.conversation?.discussions(in: file).filter(\.isInDiff) ?? [] : []
        let draft = session.writingPane == pane.id ? markup.draft : nil

        FileRows(
            file: file, comments: comments,
            // Every letter makes another draft, which is nothing to the other files.
            draft: draft?.subject.path == file.path ? draft : nil,
            discussions: discussions,
            isSplit: codeStyle.isSplit, pane: pane, lines: lines
        )
        .environment(\.fileLook, FileLook(
            gutter: Gutter(for: file, style: codeStyle, isNarrow: isPaneNarrow),
            font: codeStyle.font,
            numberFont: codeStyle.font(scaledBy: 0.88),
            marks: LineMarks(in: file, of: review, markup: markup, notesFollowLines: true, leavingOut: hidden),
            highlights: coloring.highlights,
            wordChanges: codeStyle.showsWordChanges ? coloring.wordChanges : .none,
            matches: reader.matches,
            numbers: Dictionary(comments.map { ($0.id, markup.number(of: $0, in: review)) }) { first, _ in first },
            outcomes: Dictionary(discussions.compactMap { discussion in
                review.comment(startingWith: discussion).flatMap { desk.secondPass?.outcomes[$0.id]?.label }.map { (discussion.id, $0) }
            }) { first, _ in first }
        ))
        if file.hunks.isEmpty {
            Text(file.explanationWithoutLines)
                .foregroundStyle(.palette(\.secondaryText))
                .padding(20)
                .row(nil, of: file.path, in: lines)
        }
    }
}

/// How the rows of one file look, apart from what is in them.
private struct FileLook: Equatable {
    var gutter = Gutter.none
    var font = Font.body
    var numberFont = Font.body
    var marks = LineMarks.none
    var highlights = SyntaxHighlights.none
    var wordChanges = WordChanges.none
    var matches: SearchMatches?
    /// Of its comments.
    var numbers: [Comment.ID: Int] = [:]
    /// What became of the comments that are shown as GitHub has them.
    var outcomes: [Discussion.ID: String] = [:]

    func look(of line: DiffLine, in path: String) -> LineLook {
        LineLook(
            font: font, numberFont: numberFont, highlights: highlights, changes: wordChanges[line.id],
            matches: matches?.ranges(at: line.id, in: path) ?? []
        )
    }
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

private extension EnvironmentValues {
    @Entry var fileLook = FileLook()
}

/// Every row of a file. Going through thousands of lines takes a while, so this only has what
/// decides which rows there are.
private struct FileRows: View {
    let file: ChangedFile
    let comments: [Comment]
    let draft: Markup.Draft?
    let discussions: [Discussion]
    let isSplit: Bool
    let pane: ReadingPane
    let lines: LineMap

    var body: some View {
        // Named by their place here and not by `id` on each: to find one of those, the stack would
        // have to make every row before it.
        ForEach(
            file.rows(comments: comments, draft: draft, discussions: discussions, isSplit: isSplit),
            id: \.[in: file.path]
        ) { row in
            DiffRowView(row: row, path: file.path, pane: pane, lines: lines)
        }
    }
}

private extension DiffRow {
    subscript(in path: String) -> DiffPlace { DiffPlace(path: path, row: id) }
}

private struct DiffRowView: View {
    let row: DiffRow
    let path: String
    let pane: ReadingPane
    let lines: LineMap

    @Environment(\.fileLook) private var file

    var body: some View {
        // One view, whatever is in it: scrolling far through a large diff holds on to less memory that way.
        VStack(alignment: .leading, spacing: 0) {
            switch row {
            case .line(let line):
                LineRow(line: line, look: file.look(of: line, in: path), mark: file.marks[line], gutter: file.gutter)
                    .line(line.id, of: path, in: lines)
                    .modifier(CursorLine(pane: pane, path: path, positions: [line.id]))
            case .pair(let pair):
                SplitRow(
                    path: path, pair: pair, old: pair.old.map(look), new: pair.new.map(look), marks: file.marks,
                    lines: lines, gutter: file.gutter
                )
                .modifier(CursorLine(pane: pane, path: path, positions: [pair.old?.id, pair.new?.id].compactMap(\.self)))
            case .gap(let gap):
                GapRow(gap: gap, path: path).environment(\.gutter, file.gutter).row(row.id, of: path, in: lines)
            case .comment(let comment):
                CommentNote(comment: comment, number: file.numbers[comment.id] ?? 0, pane: pane)
                    .environment(\.gutter, file.gutter).row(row.id, of: path, in: lines)
            case .draft(let draft):
                Composer(draft: draft).environment(\.gutter, file.gutter).row(row.id, of: path, in: lines)
            case .discussion(let discussion):
                DiscussionNote(discussion: discussion, outcome: file.outcomes[discussion.id])
                    .environment(\.gutter, file.gutter).row(row.id, of: path, in: lines)
            }
        }
    }

    private func look(of line: DiffLine) -> LineLook { file.look(of: line, in: path) }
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
