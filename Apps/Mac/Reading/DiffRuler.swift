import CoreText
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// Works out how tall a diff is without drawing it. Code is exact but for rare characters. What
/// people wrote is a guess, which is enough for a scroll bar.
final class DiffRuler {
    /// Left under the last file, besides what the bar covers.
    static let bottomMargin: CGFloat = 22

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
    /// Whether to find out how each line wraps, for when rows are painted where this says they are.
    /// It takes a moment longer than to estimate it.
    private let isExact: Bool

    init(isExact: Bool = false) { self.isExact = isExact }

    /// - Parameter scale: How many pixels a point has.
    func heights(of page: Page, font: CTFont, scale: CGFloat = 2) -> DiffHeights {
        if scale != self.scale { (measured, measuredCode) = ([:], [:]) }
        self.scale = scale
        let character = CodeType.size(of: font)
        let comments = Dictionary(grouping: page.comments, by: \.subject.path)
        let discussions = Dictionary(grouping: page.discussions, by: \.path)

        let known = Dictionary(grouping: page.measured, by: \.key.path).mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.key, $0.value) }) }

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

            let heights = heights(of: part, font: font, character: character)
            measured[file.path] = (part, heights)
            return (file.path, heights)
        }
        return DiffHeights(files, bottom: page.bottom)
    }

    private func heights(of part: Part, font: CTFont, character: CGSize) -> FileHeights {
        let file = part.file
        let gutter = Gutter(for: file, style: part.style, isNarrow: part.isNarrow)
        let side = part.style.isSplit ? (part.width - 1) / 2 : part.width

        func height(of line: DiffLine) -> CGFloat {
            let width = side - gutter.width
            let count = isExact ? TypesetCode.rowCount(
                of: line.text, font: font, character: character.width, tabWidth: part.style.tabWidth, width: width, scale: scale
            ) : Wrapping.lineCount(
                of: line.text, columns: width / character.width, tabWidth: part.style.tabWidth, indentShare: HangingIndent.largestShare
            )
            return CGFloat(count) * character.height + LineRow.margin * 2
        }
        /// - Parameter letter: How wide one is on average.
        func height(of words: String, size: CGFloat, spacing: CGFloat, letter: CGFloat, width: CGFloat) -> CGFloat {
            CGFloat(Wrapping.lineCount(of: words, columns: width / letter)) * (size + spacing)
        }
        func height(of note: String) -> CGFloat {
            height(of: note, size: 17, spacing: 3, letter: 6.7, width: min(496, part.width - max(12, gutter.width - 25) - 30) - 12) + 19
        }

        let code = Code(file: file, style: part.style, width: part.width, isNarrow: part.isNarrow)
        let knownCode = measuredCode[file.path].flatMap { $0.code == code ? $0.heights : nil }
        var codeHeights: [CGFloat] = []

        let rows = file.rows(
            comments: part.comments, draft: part.draft, discussions: part.discussions, isSplit: part.style.isSplit
        ).map { row -> (id: DiffRow.ID?, height: CGFloat) in
            if let height = part.measured[DiffPlace(path: file.path, row: row.id)] { return (row.id, height) }
            if let knownCode, row.isCode {
                codeHeights.append(knownCode[codeHeights.count])
                return (row.id, codeHeights[codeHeights.count - 1])
            }
            let height: CGFloat = switch row {
            case .gap: GapRow.height
            case .line(let line): height(of: line)
            case .pair(let pair): max(pair.old.map(height) ?? 0, pair.new.map(height) ?? 0)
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
            if row.isCode { codeHeights.append(height) }
            return (row.id, height)
        }
        measuredCode[file.path] = (code, codeHeights)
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
