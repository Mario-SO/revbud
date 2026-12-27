import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// What is drawn into the text of a line.
struct LineLook {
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

    @Environment(\.gutter) private var gutter

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                if !gutter.hasOneNumber { LineNumber(line.oldNumber, of: line.kind) }
                LineNumber(gutter.hasOneNumber ? line.newNumber ?? line.oldNumber : line.newNumber, of: line.kind)
            }
            .padding(.leading, 4)
            LineCode(line: line, look: look)
        }
        .padding(.vertical, Self.margin)
        .background { LineBackground(line.kind, mark: mark) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.accessibilityLabel)
    }
}

struct LineNumber: View {
    private let number: Int?
    private let kind: DiffLine.Kind

    @Environment(\.gutter) private var gutter
    @Environment(\.codeStyle) private var codeStyle

    init(_ number: Int?, of kind: DiffLine.Kind) {
        self.number = number
        self.kind = kind
    }

    var body: some View {
        Text(number.map(String.init) ?? "")
            .font(codeStyle.font(scaledBy: 0.88))
            .foregroundStyle(kind.color)
            .lineLimit(1)
            .padding(.trailing, 10)
            .frame(width: gutter.number, alignment: .trailing)
    }
}

/// The sign and the code.
struct LineCode: View {
    let line: DiffLine
    let look: LineLook

    @Environment(\.gutter) private var gutter
    @Environment(\.codeStyle) private var codeStyle

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(sign)
                .foregroundStyle(line.kind.color)
                .frame(width: gutter.sign, alignment: .leading)
            CodeText(line, in: look.highlights, changes: look.changes, matches: look.matches, tabWidth: codeStyle.tabWidth)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(codeStyle.font)
    }

    private var sign: String {
        switch line.kind {
        case .unchanged: ""
        case .added: "+"
        case .removed: "−"
        }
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
