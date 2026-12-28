import Appearance
import CoreText
@testable import DesignSystem
import PullRequests
import SwiftUI
import Testing

/// Painted code has to break where a `Text` breaks it.
@MainActor
struct TypesetCodeTests {
    private static let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular) as CTFont

    @Test func breaksWhereATextDoes() throws {
        let code = [
            "export const reasoningEffortLevels = ['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'] as const;",
            "show<T>(user: string, supportsPreview: boolean, items: readonly IActionListItem<T>[], delegate: IActionListDelegate<T>): void;",
            "a-long-name-with-dashes and/some/path/with/slashes.and.dots && more_of_it(with, arguments) || none ?? x",
            "// Words of a comment that is long enough to go on for some lines, and ends with one short word: so",
            "anExtremelyLongNameThatDoesNotFitOnAnyLineBecauseItIsLongerThanAllOfThemAndGoesOnAndOnAndOn = 1;",
            "\t\t\"name\": \"vs/sessions/contrib/sessionInputBanners\",",
            "    if a { return b(c)[d] } else { return e.f.g(h: i, j: k) }   ",
            "a.set(b.session, { ...session, ...envelope, isBacking: isBackingPayload(envelope.payload), dirty: current?.dirty ?? 1 });",
            "let 日本語 = \"日本語のテキストは長い\" + \"émoji 🎉 here\" // and more",
        ]
        var wrong: [String] = []
        var count = 0
        for text in code {
            for width in stride(from: 90.0, through: 900, by: 7.3) {
                count += 1
                let (mine, theirs) = (Self.painted(text, width), Self.shown(text, width))
                let rows = TypesetCode.rowCount(
                    of: text, font: Self.font, character: CodeType.size(of: Self.font).width, tabWidth: 4, width: width
                )
                if rows != max(mine.count, 1) { wrong.append("\(width) counts \(rows), painted \(mine)") }
                if mine != theirs { wrong.append("\(width)\n  painted \(mine)\n  text    \(theirs)") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count) of \(count): \(wrong.prefix(5).joined(separator: "\n"))")
    }

    /// Many at once, on every core, are counted like one after the other.
    @Test func countsManyLinesTheSame() {
        let character = CodeType.size(of: Self.font).width
        let lines = (0..<1000).map { (text: String(repeating: "some(words) ", count: $0 % 40), width: CGFloat(200 + $0 % 7 * 50)) }
        let one = lines.map { TypesetCode.rowCount(of: $0.text, font: Self.font, character: character, tabWidth: 4, width: $0.width) }
        #expect(TypesetCode.rowCounts(of: lines, font: Self.font, character: character, tabWidth: 4) == one)
        #expect(TypesetCode.rowCounts(of: [], font: Self.font, character: character, tabWidth: 4).isEmpty)
    }

    /// At every size there is in Settings.
    @Test(arguments: [nil, "Menlo", "Monaco", "Courier New", "Andale Mono", "PT Mono", "JetBrains Mono"])
    func isAsTallAsAText(name: String?) {
        var wrong: [String] = []
        for size in stride(from: 9.0, through: 24, by: 0.5) {
            var style = CodeStyle()
            (style.fontName, style.size) = (name, size)
            let measured = Measured()
            for text in ["let a = 1", "one\ntwo\nthree"] {
                _ = ImageRenderer(content: Ruler(measured: measured) { Text(text).font(style.font) }).cgImage
            }
            let font = name.map { CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: $0] as CFDictionary), size, nil) }
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular) as CTFont
            let mine = CodeType.measures(of: font)
            let expected: Set = [[mine.height, mine.ascent], [mine.height * 3, mine.ascent]]
            if measured.lengths != expected { wrong.append("\(size): text \(measured.lengths), painted \(expected)") }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(4).joined(separator: "\n"))")
    }

    private static func painted(_ text: String, _ width: CGFloat) -> [Int] {
        let line = DiffLine.unchanged(text, old: 1, new: 1)
        let type = CodeType(font: font, tabWidth: 4, palette: PaletteCollection.dark)
        return TypesetCode(line, in: .none, changes: [], matches: [], type: type, width: width).breaks
    }

    private static func shown(_ text: String, _ width: CGFloat) -> [Int] {
        let seen = Seen()
        // Without its indent, and in the room that leaves.
        let code = text.drop { " \t".contains($0) }
        let columns = text.prefix(text.count - code.count).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        let indent = min((CGFloat(columns) * CodeType.size(of: font).width * 2).rounded(.up) / 2, width * HangingIndent.largestShare)
        let width = width - indent
        let view = Text(String(code)).font(Font(font)).textRenderer(Listener(seen: seen)).frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        _ = ImageRenderer(content: view).cgImage
        return seen.breaks
    }
}

private final class Seen: @unchecked Sendable { var breaks: [Int] = [] }

private struct Listener: TextRenderer {
    let seen: Seen
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        seen.breaks = layout.map { line in line.flatMap { $0.characterIndices }.min().map { unsafeBitCast($0, to: Int.self) } ?? -1 }
    }
}

@MainActor private final class Measured { var lengths: Set<[CGFloat]> = [] }

private struct Ruler: Layout {
    let measured: Measured

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].dimensions(in: .unspecified)
        return CGSize(width: size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = subviews[0].dimensions(in: .unspecified)
        MainActor.assumeIsolated { _ = measured.lengths.insert([size.height, size[.firstTextBaseline]]) }
        subviews[0].place(at: bounds.origin, proposal: .unspecified)
    }
}
