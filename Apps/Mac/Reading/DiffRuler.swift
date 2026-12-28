import CoreText
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// Works out how tall a diff is without drawing it. Code is exact. What people wrote is a guess
/// until it has been in view, which is enough for a scroll bar.
final class DiffRuler {
    /// Left under the last file, besides what the bar covers.
    static let bottomMargin: CGFloat = 22
    /// Above the code of a line and below it.
    static let lineMargin: CGFloat = 2.5

    /// Everything the height depends on.
    struct Page: Equatable {
        let files: [ChangedFile]
        let folded: Set<String>
        let comments: [Comment]
        var draft: Markup.Draft?
        let discussions: [Discussion]
        let toggledMessages: Set<String>
        let style: CodeStyle
        let width: CGFloat
        let isNarrow: Bool
        let bottom: CGFloat
        /// How tall comments and threads turned out, where that is known. The others are estimated.
        var measured: [DiffPlace: CGFloat] = [:]
    }

    /// What one file needs to be measured again for.
    private struct Part: Equatable {
        let file: ChangedFile
        let comments: [Comment]
        let draft: Markup.Draft?
        let discussions: [Discussion]
        let toggledMessages: Set<String>
        let style: CodeStyle
        let width: CGFloat
        let isNarrow: Bool
        let measured: [DiffPlace: CGFloat]
    }

    /// What the height of its lines depends on.
    private struct Code: Equatable {
        let file: ChangedFile
        let style: CodeStyle
        let width: CGFloat
        let isNarrow: Bool
    }

    /// Kept too, because comments come and go between lines that stay as they are.
    private var measuredCode: [String: (code: Code, heights: [CGFloat])] = [:]

    /// Kept, because writing a comment changes the height of one file with each letter.
    private var measured: [String: (part: Part, heights: FileHeights)] = [:]

    private var scale: CGFloat = 2

    /// - Parameter scale: How many pixels a point has.
    func heights(of page: Page, font: CTFont, scale: CGFloat = 2) -> DiffHeights {
        if scale != self.scale { (measured, measuredCode) = ([:], [:]) }
        self.scale = scale
        let character = CodeType.size(of: font)
        let comments = Dictionary(grouping: page.comments, by: \.subject.path)
        let discussions = Dictionary(grouping: page.discussions, by: \.path)

        let known = Dictionary(grouping: page.measured, by: \.key.path).mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.key, $0.value) }) }

        measureCode(of: page, font: font, character: character)
        let files = page.files.map { file -> (path: String, heights: FileHeights) in
            if page.folded.contains(file.path) {
                return (file.path, FileHeights(header: 0, rows: [(nil, WindowLayout.headerHeight)]))
            }
            let part = Part(
                file: file, comments: comments[file.path] ?? [],
                draft: page.draft?.subject.path == file.path ? page.draft : nil,
                discussions: discussions[file.path] ?? [], toggledMessages: page.toggledMessages,
                style: page.style, width: page.width, isNarrow: page.isNarrow, measured: known[file.path] ?? [:]
            )
            if let known = measured[file.path], known.part == part { return (file.path, known.heights) }

            let heights = heights(of: part)
            measured[file.path] = (part, heights)
            return (file.path, heights)
        }
        return DiffHeights(files, bottom: page.bottom)
    }

    /// Counts the rows of every line that wasn't counted at this width before.
    private func measureCode(of page: Page, font: CTFont, character: CGSize) {
        let new = page.files.filter { !page.folded.contains($0.path) }
            .map { Code(file: $0, style: page.style, width: page.width, isNarrow: page.isNarrow) }
            .filter { measuredCode[$0.file.path]?.code != $0 }
        guard !new.isEmpty else { return }

        let isSplit = page.style.isSplit
        /// One line in each row, or two beside each other.
        let rows = new.map { code in
            code.file.hunks.flatMap { hunk -> [[DiffLine]] in
                isSplit ? hunk.pairs.map { [$0.old, $0.new].compactMap(\.self) } : hunk.lines.map { [$0] }
            }
        }
        let lines = zip(new, rows).flatMap { code, rows -> [(text: String, width: CGFloat)] in
            let side = isSplit ? (page.width - 1) / 2 : page.width
            let width = side - Gutter(for: code.file, style: page.style, isNarrow: page.isNarrow).width
            return rows.joined().map { ($0.text, width) }
        }
        var counts = TypesetCode.rowCounts(
            of: lines, font: font, character: character.width, tabWidth: page.style.tabWidth, scale: scale
        )[...]
        for (code, rows) in zip(new, rows) {
            measuredCode[code.file.path] = (code, rows.map { row in
                defer { counts = counts.dropFirst(row.count) }
                return CGFloat(counts.prefix(row.count).max() ?? 0) * character.height + Self.lineMargin * 2
            })
        }
    }

    private func heights(of part: Part) -> FileHeights {
        let file = part.file
        let gutter = Gutter(for: file, style: part.style, isNarrow: part.isNarrow)
        /// - Parameter letter: How wide one is on average.
        func height(of words: String, size: CGFloat, spacing: CGFloat, letter: CGFloat, width: CGFloat) -> CGFloat {
            CGFloat(Wrapping.lineCount(of: words, columns: width / letter)) * (size + spacing)
        }
        func height(of note: String) -> CGFloat {
            height(of: note, size: 17, spacing: 3, letter: 6.7, width: min(496, part.width - max(12, gutter.width - 25) - 30) - 12) + 19
        }

        var code = (measuredCode[file.path]?.heights ?? [])[...]

        let rows = file.rows(
            comments: part.comments, draft: part.draft, discussions: part.discussions, isSplit: part.style.isSplit
        ).map { row -> (id: DiffRow.ID?, height: CGFloat) in
            if let height = part.measured[DiffPlace(path: file.path, row: row.id)] { return (row.id, height) }
            let height: CGFloat = switch row {
            case .gap: GapRow.height
            case .line, .pair: code.popFirst() ?? 0
            case .comment(let comment): height(of: comment.text)
            case .draft(let draft): height(of: draft.text) + 36
            case .discussion(let discussion):
                if discussion.isResolved != part.toggledMessages.contains(discussion.id + " thread") {
                    34
                } else {
                    discussion.messages.reduce(6) {
                        $0 + 40 + height(of: $1.text, size: 16, spacing: 3, letter: 6.4, width: min(536, part.width - gutter.width))
                    }
                }
            }
            return (row.id, height)
        }
        return FileHeights(
            header: WindowLayout.headerHeight,
            rows: file.hunks.isEmpty ? rows + [(nil, 56)] : rows
        )
    }
}

extension DiffRow {
    /// Whether it is a line or two, and not something between them.
    var isCode: Bool {
        switch self {
        case .line, .pair: true
        case .gap, .comment, .draft, .discussion: false
        }
    }

    var isGap: Bool { if case .gap = self { true } else { false } }

    /// Whether it is something that was said.
    var isNote: Bool {
        switch self {
        case .comment, .draft, .discussion: true
        case .gap, .line, .pair: false
        }
    }
}

extension DiffRuler.Page {
    /// Everything a pane shows of a review.
    init(
        of review: Review, in pane: ReadingPane, session: ReadingSession, showsDiscussions: Bool,
        style: CodeStyle, width: CGFloat, isNarrow: Bool, bottomInset: CGFloat
    ) {
        let reader = session.reader
        let files = reader.files(in: pane)
        let hidden = session.commentsOnGitHub
        self.init(
            files: files,
            folded: Set(files.map(\.path).filter { reader.isFolded($0, in: pane) }),
            comments: review.comments.filter { !hidden.contains($0.id) },
            draft: session.writingPane == pane.id ? session.markup.draft : nil,
            discussions: showsDiscussions ? session.desk.conversation?.discussions.filter(\.isInDiff) ?? [] : [],
            toggledMessages: session.toggledMessages,
            style: style, width: width, isNarrow: isNarrow, bottom: bottomInset + DiffRuler.bottomMargin
        )
    }
}
