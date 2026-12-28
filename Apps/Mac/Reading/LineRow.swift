import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// What is drawn into the text of a line.
struct LineLook {
    let font: Font
    let numberFont: Font
    let highlights: SyntaxHighlights
    let changes: [Range<Int>]
    let matches: [Range<Int>]
}

/// The room beside the code for line numbers. It grows with the code's size and with the numbers.
struct Gutter: Hashable {
    /// Of one line number, with its margin.
    let number: CGFloat
    let sign: CGFloat
    /// Where code starts. Comments line up with it.
    let width: CGFloat
    /// In a narrow pane a line has one number, so more of it is code: the new one if it has one.
    let hasOneNumber: Bool

    private init(number: CGFloat, sign: CGFloat, width: CGFloat, hasOneNumber: Bool) {
        self.number = number
        self.sign = sign
        self.width = width
        self.hasOneNumber = hasOneNumber
    }

    init(for file: ChangedFile, style: CodeStyle, isNarrow: Bool = false) {
        let last = file.hunks.last?.lines.last
        let digits = max(3, String(max(last?.oldNumber ?? 0, last?.newNumber ?? 0)).count)

        number = (CGFloat(digits) * style.size * 0.88 * 0.62).rounded(.up) + 12
        sign = (style.size * 1.4).rounded()
        hasOneNumber = style.isSplit || isNarrow
        width = number * (hasOneNumber ? 1 : 2) + sign + 4
    }
}

extension Gutter {
    /// For what isn't beside code.
    static let none = Gutter(number: 0, sign: 0, width: 0, hasOneNumber: true)
}

extension EnvironmentValues {
    @Entry var gutter = Gutter.none
}

/// A line of code with its number on both sides of the diff.
struct LineRow: View {
    /// Above the code and below it.
    static let margin: CGFloat = 2.5

    let line: DiffLine
    let look: LineLook
    let mark: LineMark?
    let gutter: Gutter

    var body: some View {
        LineCode(
            line: line, look: look, gutter: gutter,
            // Where there is room for one number it is the new one, or the old one if there is no other.
            old: gutter.hasOneNumber ? nil : line.oldNumber,
            new: gutter.hasOneNumber ? line.newNumber ?? line.oldNumber : line.newNumber
        )
        .background { LineBackground(line.kind, mark: mark) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.accessibilityLabel)
    }
}

/// The numbers, the sign and the code. Thousands of these scroll by, so what is in one is set
/// straight on its text and laid out in one go, instead of in stacks and frames inside each other.
struct LineCode: View {
    let line: DiffLine
    let look: LineLook
    let gutter: Gutter
    var old: Int?
    let new: Int?

    @Environment(\.codeStyle) private var codeStyle

    var body: some View {
        LineColumns(gutter: gutter) {
            number(old)
            number(new)
            Text(sign).font(look.font).foregroundStyle(line.kind.color)
            CodeText(
                line, in: look.highlights, changes: look.changes, matches: look.matches, tabWidth: codeStyle.tabWidth, font: look.font
            )
        }
    }

    private func number(_ number: Int?) -> Text {
        Text(number.map(String.init) ?? "").font(look.numberFont).foregroundStyle(line.kind.color)
    }

    private var sign: String {
        switch line.kind {
        case .unchanged: ""
        case .added: "+"
        case .removed: "−"
        }
    }
}

/// Two numbers, a sign and code, all on one baseline. The first number has no room of its own
/// where the gutter is for one.
private struct LineColumns: Layout {
    let gutter: Gutter

    private var codeStart: CGFloat { gutter.width }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let code = subviews[3].sizeThatFits(codeProposal(in: proposal.width))
        return CGSize(width: proposal.width ?? codeStart + code.width, height: code.height + LineRow.margin * 2)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let top = bounds.minY + LineRow.margin
        let code = codeProposal(in: bounds.width)
        let baseline = top + subviews[3].dimensions(in: code)[.firstTextBaseline]

        for (index, end) in [codeStart - gutter.sign - gutter.number, codeStart - gutter.sign].enumerated() {
            let number = subviews[index].dimensions(in: .unspecified)
            guard number.width > 0 else { continue }
            let start = CGPoint(x: bounds.minX + end - 10 - number.width, y: baseline - number[.firstTextBaseline])
            subviews[index].place(at: start, proposal: .unspecified)
        }
        subviews[2].place(at: CGPoint(x: bounds.minX + codeStart - gutter.sign, y: top), proposal: .unspecified)
        subviews[3].place(at: CGPoint(x: bounds.minX + codeStart, y: top), proposal: code)
    }

    private func codeProposal(in width: CGFloat?) -> ProposedViewSize {
        ProposedViewSize(width: width.map { max($0 - codeStart, 0) }, height: nil)
    }
}

private extension DiffLine.Kind {
    var color: PaletteStyle {
        switch self {
        case .unchanged: .palette(\.secondaryText)
        case .added: .palette(\.added)
        case .removed: .palette(\.removed)
        }
    }
}

extension DiffLine {
    var accessibilityLabel: String {
        let number = newNumber ?? oldNumber ?? 0
        return switch kind {
        case .unchanged: "Line \(number), \(text)"
        case .added: "Added line \(number), \(text)"
        case .removed: "Removed line \(number), \(text)"
        }
    }
}
