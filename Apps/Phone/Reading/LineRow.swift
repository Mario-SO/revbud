import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// A line of code. The phone shows one number instead of two, and wraps long lines so that
/// reading never needs a sideways scroll.
struct LineRow: View {
    static let numberWidth: CGFloat = 32
    static let spacing: CGFloat = 8

    let line: DiffLine
    let highlights: SyntaxHighlights
    let mark: LineMark?

    @ScaledMetric(relativeTo: .caption) private var numberWidth = Self.numberWidth

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            Text((line.newNumber ?? line.oldNumber).map(String.init) ?? "")
                .font(.caption2.monospaced())
                .foregroundStyle(numberColor)
                .frame(width: numberWidth, alignment: .trailing)
            CodeText(line, in: highlights)
                .font(.caption.monospaced())
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .padding(.trailing, 10)
        .background { LineBackground(line.kind, mark: mark) }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(change)
    }

    private var numberColor: PaletteStyle {
        switch line.kind {
        case .unchanged: .palette(\.secondaryText)
        case .added: .palette(\.added)
        case .removed: .palette(\.removed)
        }
    }

    private var change: String {
        switch line.kind {
        case .unchanged: ""
        case .added: "Added"
        case .removed: "Removed"
        }
    }
}
