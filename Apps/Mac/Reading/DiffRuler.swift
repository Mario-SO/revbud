import CoreText
import DesignSystem
import PullRequests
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
        let draft: Markup.Draft?
        let discussions: [Discussion]
        let toggledMessages: Set<String>
        let style: CodeStyle
        let width: CGFloat
        let isNarrow: Bool
        let bottom: CGFloat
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
    }

    /// Kept, because writing a comment changes the height of one file with each letter.
    private var measured: [String: (part: Part, heights: FileHeights)] = [:]

    func heights(of page: Page, font: CTFont) -> DiffHeights {
        let character = Self.size(of: font)
        let comments = Dictionary(grouping: page.comments, by: \.subject.path)
        let discussions = Dictionary(grouping: page.discussions, by: \.path)

        let files = page.files.map { file -> (path: String, heights: FileHeights) in
            if page.folded.contains(file.path) {
                return (file.path, FileHeights(header: 0, rows: [(nil, WindowLayout.headerHeight)]))
            }
            let part = Part(
                file: file, comments: comments[file.path] ?? [],
                draft: page.draft?.subject.path == file.path ? page.draft : nil,
                discussions: discussions[file.path] ?? [], toggledMessages: page.toggledMessages,
                style: page.style, width: page.width, isNarrow: page.isNarrow
            )
            if let known = measured[file.path], known.part == part { return (file.path, known.heights) }

            let heights = Self.heights(of: part, character: character)
            measured[file.path] = (part, heights)
            return (file.path, heights)
        }
        return DiffHeights(files, bottom: page.bottom)
    }

    private static func heights(of part: Part, character: CGSize) -> FileHeights {
        let file = part.file
        let gutter = Gutter(for: file, style: part.style, isNarrow: part.isNarrow)
        let side = part.style.isSplit ? (part.width - 1) / 2 : part.width
        let columns = (side - gutter.width) / character.width

        func height(of line: DiffLine) -> CGFloat {
            let count = Wrapping.lineCount(
                of: line.text, columns: columns, tabWidth: part.style.tabWidth, indentShare: HangingIndent.largestShare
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

        let rows = file.rows(
            comments: part.comments, draft: part.draft, discussions: part.discussions, isSplit: part.style.isSplit
        ).map { row -> (id: DiffRow.ID?, height: CGFloat) in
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
            return (row.id, height)
        }
        return FileHeights(
            header: WindowLayout.headerHeight,
            rows: file.hunks.isEmpty ? rows + [(nil, 56)] : rows
        )
    }

    /// Of one character, where all are as wide.
    private static func size(of font: CTFont) -> CGSize {
        var letter: UniChar = 0x30
        var glyph = CGGlyph()
        CTFontGetGlyphsForCharacters(font, &letter, &glyph, 1)
        return CGSize(
            width: CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, nil, 1),
            // Lines are set on whole points.
            height: (CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)).rounded(.up)
        )
    }
}
