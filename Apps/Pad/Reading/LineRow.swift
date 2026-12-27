import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// A line of code with its number on both sides of the diff, and a comment's number at the end.
struct LineRow: View {
    let line: DiffLine
    let highlights: SyntaxHighlights
    let mark: LineMark?
    let number: Int?

    @ScaledMetric(relativeTo: .footnote) private var numberWidth = 38

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            lineNumber(line.oldNumber)
            lineNumber(line.newNumber)
            CodeText(line, in: highlights)
                .font(.footnote.monospaced())
                .frame(maxWidth: .infinity, alignment: .leading)
            if let number { CommentNumber(number) }
        }
        .padding(.vertical, 3)
        .padding(.trailing, 12)
        .background { LineBackground(line.kind, mark: mark) }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(change)
    }

    private func lineNumber(_ number: Int?) -> some View {
        Text(number.map(String.init) ?? "")
            .font(.caption.monospaced())
            .foregroundStyle(.palette(\.secondaryText))
            .frame(width: numberWidth, alignment: .trailing)
    }

    private var change: String {
        switch line.kind {
        case .unchanged: ""
        case .added: "Added"
        case .removed: "Removed"
        }
    }
}
