import Appearance
import CoreText
import Foundation
import PullRequests
#if canImport(AppKit)
import AppKit
#else
import UIKit
#endif

/// How code is set when it is painted: the typeface, its measures, and the colours of a palette.
public struct CodeType {
    public let font: CTFont
    /// Of one character, where all are as wide. Lines are set on whole points.
    public let character: CGSize
    /// From the top of a line to its baseline.
    public let ascent: CGFloat
    fileprivate let tabWidth: Int
    fileprivate let scale: CGFloat
    fileprivate let plain: [CFString: Any]
    fileprivate let roles: [SyntaxRole: CGColor]
    fileprivate let match: CGColor
    fileprivate let added: CGColor
    fileprivate let removed: CGColor

    /// - Parameter scale: How many pixels a point has. Views start on whole ones, and so does this.
    public init(font: CTFont, tabWidth: Int, palette: Palette, scale: CGFloat = 2) {
        self.font = font
        self.scale = scale
        self.tabWidth = tabWidth
        character = Self.size(of: font)
        ascent = Self.measures(of: font).ascent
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
            height: measures(of: font).height
        )
    }

    /// Of a line in a `Text`, which are whole points.
    public static func measures(of font: CTFont) -> (ascent: CGFloat, height: CGFloat) {
        let (ascent, descent) = (CTFontGetAscent(font).rounded(), CTFontGetDescent(font))
        // The system's own fonts, whose names start with a dot, get a little more room when small.
        let isRoomy = CTFontGetSize(font) < 24 && (CTFontCopyPostScriptName(font) as String).hasPrefix(".")
        return (ascent, ascent + descent.rounded(isRoomy ? .up : .toNearestOrAwayFromZero))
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
        indent = Self.indent(of: indentColumns, character: type.character.width, width: width, scale: type.scale)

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

    private static func indent(of columns: Int, character: CGFloat, width: CGFloat, scale: CGFloat) -> CGFloat {
        min((CGFloat(columns) * character * scale).rounded(.up) / scale, width * HangingIndent.largestShare)
    }

    /// How many rows a line will have, without making it ready to paint.
    public static func rowCount(
        of line: String, font: CTFont, character: CGFloat, tabWidth: Int, width: CGFloat, scale: CGFloat = 2
    ) -> Int {
        // Most lines fit, and counting bytes is quick. A tab can be as wide as a whole stop.
        let tabs = line.utf8.count { $0 == UInt8(ascii: "\t") }
        if CGFloat(line.utf8.count + tabs * (tabWidth - 1)) * character <= width { return 1 }

        let (spaces, code) = CodePiece.pieces(of: line, spans: [], changes: [], matches: [], tabWidth: tabWidth).splitAfterIndent
        let text = code.map(\.text).joined()
        let columns = spaces.reduce(0) { $0 + $1.text.utf8.count }
        let room = max(width - indent(of: columns, character: character, width: width, scale: scale), character)
        if CGFloat(text.utf8.count) * character <= room { return 1 }

        let attributes = [kCTFontAttributeName: font] as CFDictionary
        guard let set = CFAttributedStringCreate(nil, text as CFString, attributes) else { return 1 }
        let whole = CTLineCreateWithAttributedString(set)
        if CTLineGetTypographicBounds(whole, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(whole) <= room + 0.01 { return 1 }

        // Core Text would be quicker, but now and then it counts a row less than there will be.
        return max(NSTextLayoutManager.lines(of: text, font: font, width: room).count, 1)
    }

    /// The same for many lines, on every core: a large pull request has tens of thousands.
    public static func rowCounts(
        of lines: [(text: String, width: CGFloat)], font: CTFont, character: CGFloat, tabWidth: Int, scale: CGFloat = 2
    ) -> [Int] {
        nonisolated(unsafe) let font = font // Never changes, so it can be anywhere.
        let share = 128
        var counts = [Int](repeating: 1, count: lines.count)
        counts.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let counts = buffer // No two write to the same place.
            DispatchQueue.concurrentPerform(iterations: (lines.count + share - 1) / share) { part in
                for index in (part * share)..<min((part + 1) * share, lines.count) {
                    counts[index] = rowCount(
                        of: lines[index].text, font: font, character: character, tabWidth: tabWidth, width: lines[index].width, scale: scale
                    )
                }
            }
        }
        return counts
    }

    /// At least one, because an empty line is as tall as any.
    public var rowCount: Int { max(rows.count, 1) }

    /// Where each row starts, in UTF-16 units from the first letter of the code.
    var breaks: [Int] { rows.map { CTLineGetStringRange($0).location } }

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
        // Core Text has its own idea of where to break: it leaves a word alone on the last row, where
        // a `Text` takes the one before along.
        let starts = NSTextLayoutManager.lines(of: CFAttributedStringGetString(text) as String, font: type.font, width: width)
            .map(\.characterRange.location)
        return zip(starts, starts.dropFirst() + [length]).map { start, end in
            CTTypesetterCreateLine(setter, CFRange(location: start, length: end - start))
        }
    }
}

private extension NSTextLayoutManager {
    /// Set as in a `Text`.
    static func lines(of text: String, font: CTFont, width: CGFloat) -> [NSTextLineFragment] {
        let style = NSMutableParagraphStyle()
        style.lineBreakStrategy = .standard
        let content = NSTextContentStorage()
        let layout = NSTextLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: 0))
        container.lineFragmentPadding = 0
        layout.textContainer = container
        content.addTextLayoutManager(layout)
        content.attributedString = NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style])

        var lines: [NSTextLineFragment] = []
        layout.enumerateTextLayoutFragments(from: nil, options: .ensuresLayout) { fragment in
            lines += fragment.textLineFragments
            return true
        }
        return lines
    }
}

extension CGColor {
    public static func of(_ color: HexColor, opacity: Double = 1) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: opacity)
    }
}
