import Appearance
import PullRequests
import SwiftUI

/// One line of code in the colours of the current palette, with the words that changed and the
/// places a search found marked behind it.
public struct CodeText: View {
    private let line: DiffLine
    private let spans: [SyntaxHighlights.Span]
    private let changes: [Range<Int>]
    private let matches: [Range<Int>]
    private let tabWidth: Int
    private let font: Font?

    @Environment(\.palette) private var palette

    /// - Parameters:
    ///   - changes: The words that changed, in UTF-16 units from the start of the line.
    ///   - matches: What a search found, counted the same way.
    ///   - tabWidth: How many columns apart the tab stops are.
    ///   - font: Nil for the one of the views around it. With thousands of lines it is quicker to say.
    public init(
        _ line: DiffLine,
        in highlights: SyntaxHighlights = .none,
        changes: [Range<Int>] = [],
        matches: [Range<Int>] = [],
        tabWidth: Int = 4,
        font: Font? = nil
    ) {
        self.line = line
        self.spans = highlights[line.id]
        self.changes = changes
        self.matches = matches
        self.tabWidth = tabWidth
        self.font = font
    }

    public var body: some View {
        let pieces = CodePiece.pieces(of: line.text, spans: spans, changes: changes, matches: matches, tabWidth: tabWidth)
        let (indent, code) = pieces.splitAfterIndent

        HangingIndent {
            text(colored(indent)).lineLimit(1)
            // An empty line still needs a character, or it would have no height.
            text(code.isEmpty ? AttributedString(" ") : colored(code))
        }
    }

    private func text(_ colored: AttributedString) -> Text {
        let text = Text(colored).foregroundStyle(.palette(\.text))
        return font.map(text.font) ?? text
    }

    private func colored(_ pieces: [CodePiece]) -> AttributedString {
        pieces.reduce(into: AttributedString()) { colored, piece in
            var text = AttributedString(piece.text)
            if let role = piece.role { text.foregroundColor = Color(palette.color(for: role)) }
            if let background = background(of: piece) { text.backgroundColor = background }
            colored += text
        }
    }

    private func background(of piece: CodePiece) -> Color? {
        // Colours are darker in light themes, and would drown the code on them.
        let strength = palette.isDark ? 0.28 : 0.16

        return switch (piece.mark, line.kind) {
        case (.match, _): Color(palette.pen).opacity(0.35)
        case (.change, .added): Color(palette.added).opacity(strength)
        case (.change, .removed): Color(palette.removed).opacity(strength)
        case (.change, .unchanged), (nil, _): nil
        }
    }
}

/// A run of a line that is drawn in one way.
struct CodePiece: Hashable {
    enum Mark: Hashable {
        case change, match
    }

    /// Ready to draw: tabs are already spaces.
    let text: String
    let role: SyntaxRole?
    /// A match is drawn over a change, because the person is looking for it right now.
    let mark: Mark?

    /// Cuts a line once, wherever the way it is drawn changes. Each list of ranges must be in
    /// order and must not overlap itself. Whatever lies past the end of the line is ignored.
    static func pieces(
        of line: String,
        spans: [SyntaxHighlights.Span],
        changes: [Range<Int>],
        matches: [Range<Int>],
        tabWidth: Int
    ) -> [CodePiece] {
        // The "\r" of a Windows line ending would be drawn as a second, empty line.
        let text = line.utf8.last == UInt8(ascii: "\r") ? String(line.unicodeScalars.dropLast()) : line
        let length = text.utf16.count
        let hasTabs = text.utf8.contains(UInt8(ascii: "\t"))

        let ranges = spans.map(\.range) + changes + matches
        let cuts = Set(ranges.flatMap { [$0.lowerBound, $0.upperBound] } + [length])
            .filter { 0 < $0 && $0 <= length }
            .sorted()

        var spans = spans[...]
        var changes = changes[...]
        var matches = matches[...]
        var start = 0
        var index = text.startIndex
        var column = 0

        return cuts.map { cut in
            let end = text.utf16.index(index, offsetBy: cut - start)
            defer { (start, index) = (cut, end) }

            while let span = spans.first, span.range.upperBound <= start { spans.removeFirst() }
            while let change = changes.first, change.upperBound <= start { changes.removeFirst() }
            while let match = matches.first, match.upperBound <= start { matches.removeFirst() }

            let mark: Mark? =
                if matches.first?.contains(start) == true { .match }
                else if changes.first?.contains(start) == true { .change }
                else { nil }

            let part = text[index..<end]

            return CodePiece(
                text: hasTabs ? expandTabs(in: part, from: &column, width: max(tabWidth, 1)) : String(part),
                role: spans.first.flatMap { $0.range.contains(start) ? $0.role : nil },
                mark: mark
            )
        }
    }

    /// Replaces each tab by the spaces that reach the next tab stop, which depends on the column
    /// the piece starts in.
    private static func expandTabs(in text: Substring, from column: inout Int, width: Int) -> String {
        var expanded = ""

        for character in text {
            let columns = character == "\t" ? width - column % width : 1
            if character == "\t" {
                expanded += String(repeating: " ", count: columns)
            } else {
                expanded.append(character)
            }
            column += columns
        }
        return expanded
    }
}

extension [CodePiece] {
    /// The spaces a line starts with, and the code after them.
    var splitAfterIndent: (indent: [CodePiece], code: [CodePiece]) {
        guard let index = firstIndex(where: { $0.text.contains { $0 != " " } }) else { return (self, []) }

        let piece = self[index]
        let code = piece.text.drop { $0 == " " }
        let spaces = piece.text[..<code.startIndex]

        return (
            self[..<index] + (spaces.isEmpty ? [] : [CodePiece(text: String(spaces), role: nil, mark: piece.mark)]),
            [CodePiece(text: String(code), role: piece.role, mark: piece.mark)] + self[(index + 1)...]
        )
    }
}

extension EnvironmentValues {
    @Entry public var syntaxHighlighter: any SyntaxHighlighter = PlainText()
}

/// Finds nothing, which draws every line in the palette's text colour.
private struct PlainText: SyntaxHighlighter {
    func highlight(_ file: ChangedFile) async -> SyntaxHighlights { .none }
}
