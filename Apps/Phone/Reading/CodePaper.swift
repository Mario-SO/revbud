import Appearance
import DesignSystem
import PullRequests
import UIKit

/// What code is set on: the type, the colours, and how wide everything is. All lines share one, and
/// there is a new one when any of it changes.
struct CodePaper: Equatable {
    let palette: Palette
    let style: CodeStyle
    let width: CGFloat
    /// How many digits the longest line number has.
    let digits: Int

    let type: CodeType
    let numberFont: UIFont
    /// Where the code starts.
    let gutter: CGFloat
    private let scale: CGFloat

    static let lineMargin: CGFloat = 3
    static let gapHeight: CGFloat = 34
    private static let trailing: CGFloat = 12

    init(palette: Palette, style: CodeStyle, width: CGFloat, scale: CGFloat, digits: Int) {
        self.palette = palette
        self.style = style
        self.width = width
        self.scale = scale
        self.digits = max(digits, 2)
        let font = UIFont.monospacedSystemFont(ofSize: style.size, weight: .regular) as CTFont
        type = CodeType(font: font, tabWidth: Self.tabWidth(of: style), palette: palette, scale: scale)
        numberFont = .monospacedDigitSystemFont(ofSize: (style.size * 0.84).rounded(), weight: .regular)
        let number = ("0" as NSString).size(withAttributes: [.font: numberFont]).width
        gutter = (number * CGFloat(self.digits) + 23).rounded(.up)
    }

    static func == (one: Self, other: Self) -> Bool {
        one.palette == other.palette && one.style == other.style && one.width == other.width && one.digits == other.digits
    }

    var codeWidth: CGFloat { max(width - gutter - Self.trailing, 60) }

    /// How tall each of some lines is, worked out on every core.
    func heights(of lines: [DiffLine]) -> [CGFloat] {
        let width = codeWidth
        return TypesetCode.rowCounts(
            of: lines.map { ($0.text, width) }, font: type.font, character: type.character.width,
            tabWidth: Self.tabWidth(of: style), scale: scale
        ).map { CGFloat($0) * type.character.height + 2 * Self.lineMargin }
    }

    /// There is little room for deep indents.
    private static func tabWidth(of style: CodeStyle) -> Int { min(style.tabWidth, 2) }
}
