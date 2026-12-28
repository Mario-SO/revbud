import Appearance
import CoreText
import Foundation
import PullRequests

/// How code is set when it is painted: the typeface, its measures, and the colours of a palette.
public struct CodeType {
    public let font: CTFont
    /// Of one character, where all are as wide. Lines are set on whole points.
    public let character: CGSize
    fileprivate let ascent: CGFloat
    fileprivate let tabWidth: Int
    fileprivate let plain: [CFString: Any]
    fileprivate let roles: [SyntaxRole: CGColor]
    fileprivate let match: CGColor
    fileprivate let added: CGColor
    fileprivate let removed: CGColor

    public init(font: CTFont, tabWidth: Int, palette: Palette) {
        self.font = font
        self.tabWidth = tabWidth
        character = Self.size(of: font)
        ascent = CTFontGetAscent(font)
        plain = [
            kCTFontAttributeName: font, kCTForegroundColorAttributeName: CGColor.of(palette.text),
            kCTLigatureAttributeName: 1,
        ]
        roles = Dictionary(uniqueKeysWithValues: SyntaxRole.allCases.map { ($0, CGColor.of(palette.color(for: $0))) })
        // The same as in `CodeText`.
        let strength = palette.isDark ? 0.28 : 0.16
        match = .of(palette.pen, opacity: 0.35)
        added = .of(palette.added, opacity: strength)
        removed = .of(palette.removed, opacity: strength)
    }

    public static func size(of font: CTFont) -> CGSize {
        var letter: UniChar = 0x30
        var glyph = CGGlyph()
        CTFontGetGlyphsForCharacters(font, &letter, &glyph, 1)
        return CGSize(
            width: CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, nil, 1),
            height: (CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)).rounded(.up)
        )
    }
}

/// One line of code, broken where it has to be and ready to paint. It looks like `CodeText`, which
/// is a view, and thousands of views are slow to scroll.
public struct TypesetCode {
    private let type: CodeType
    private let indent: CGFloat
    private let rows: [CTLine]
    private let backgrounds: [(row: Int, start: CGFloat, end: CGFloat, color: CGColor)]

    public init(
        _ line: DiffLine, in highlights: SyntaxHighlights, changes: [Range<Int>], matches: [Range<Int>],
        type: CodeType, width: CGFloat
    ) {
        self.type = type
        let pieces = CodePiece.pieces(
            of: line.text, spans: highlights[line.id], changes: changes, matches: matches, tabWidth: type.tabWidth
        )
        let (spaces, code) = pieces.splitAfterIndent
        let indentColumns = spaces.reduce(0) { $0 + $1.text.utf8.count }
        indent = min(CGFloat(indentColumns) * type.character.width, width * HangingIndent.largestShare)

        guard !code.isEmpty else {
            (rows, backgrounds) = ([], [])
            return
        }

        let text = CFAttributedStringCreateMutable(nil, 0)!
        CFAttributedStringReplaceString(text, CFRange(), code.map(\.text).joined() as CFString)
        let length = CFAttributedStringGetLength(text)
        CFAttributedStringSetAttributes(text, CFRange(location: 0, length: length), type.plain as CFDictionary, true)

        var marked: [(range: Range<Int>, color: CGColor)] = []
        var start = 0
        for piece in code {
            let end = start + piece.text.utf16.count
            defer { start = end }
            if let role = piece.role, let color = type.roles[role] {
                CFAttributedStringSetAttribute(text, CFRange(location: start, length: end - start), kCTForegroundColorAttributeName, color)
            }
            switch (piece.mark, line.kind) {
            case (.match, _): marked.append((start..<end, type.match))
            case (.change, .added): marked.append((start..<end, type.added))
            case (.change, .removed): marked.append((start..<end, type.removed))
            case (.change, .unchanged), (nil, _): break
            }
        }

        let room = max(width - indent, type.character.width)
        rows = Self.rows(of: text, length: length, in: room, type: type)
        backgrounds = rows.enumerated().flatMap { index, row -> [(row: Int, start: CGFloat, end: CGFloat, color: CGColor)] in
            guard !marked.isEmpty else { return [] }
            let shown = CTLineGetStringRange(row)
            return marked.compactMap { mark in
                let part = mark.range.clamped(to: shown.location..<(shown.location + shown.length))
                guard !part.isEmpty else { return nil }
                return (
                    index, CTLineGetOffsetForStringIndex(row, part.lowerBound, nil),
                    CTLineGetOffsetForStringIndex(row, part.upperBound, nil), mark.color
                )
            }
        }
    }

    /// At least one, because an empty line is as tall as any.
    public var rowCount: Int { max(rows.count, 1) }

    /// - Parameter origin: The top left corner, where y counts downwards.
    public func draw(at origin: CGPoint, in context: CGContext) {
        let x = origin.x + indent
        for part in backgrounds {
            context.setFillColor(part.color)
            context.fill(CGRect(
                x: x + part.start, y: origin.y + CGFloat(part.row) * type.character.height,
                width: part.end - part.start, height: type.character.height
            ))
        }
        for (index, row) in rows.enumerated() {
            context.textPosition = CGPoint(x: x, y: origin.y + CGFloat(index) * type.character.height + type.ascent)
            CTLineDraw(row, context)
        }
    }

    /// Most lines fit, and need no looking for where to break.
    private static func rows(of text: CFAttributedString, length: Int, in width: CGFloat, type: CodeType) -> [CTLine] {
        let whole = CTLineCreateWithAttributedString(text)
        // Spaces at the end may hang over the edge.
        if CTLineGetTypographicBounds(whole, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(whole) <= width + 0.01 { return [whole] }

        let setter = CTTypesetterCreateWithAttributedString(text)
        var rows: [CTLine] = []
        var start = 0
        while start < length {
            let count = max(CTTypesetterSuggestLineBreak(setter, start, width), 1)
            rows.append(CTTypesetterCreateLine(setter, CFRange(location: start, length: count)))
            start += count
        }
        return rows
    }
}

extension CGColor {
    public static func of(_ color: HexColor, opacity: Double = 1) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: opacity)
    }
}
