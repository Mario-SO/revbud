import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// A line of code with its number on both sides of the diff.
struct LineRow: View {
    /// Where code starts. Comments line up with it.
    static let gutter: CGFloat = 102

    let line: DiffLine
    let highlights: SyntaxHighlights
    let mark: LineMark?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            number(line.oldNumber)
            number(line.newNumber)
            Text(sign)
                .foregroundStyle(changeColor)
                .frame(width: 18, alignment: .leading)
            CodeText(line, in: highlights)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12.5, design: .monospaced))
        .padding(.vertical, 2.5)
        .background { LineBackground(line.kind, mark: mark) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private func number(_ number: Int?) -> some View {
        Text(number.map(String.init) ?? "")
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(changeColor)
            .frame(width: 32, alignment: .trailing)
            .padding(.trailing, 10)
    }

    private var sign: String {
        switch line.kind {
        case .unchanged: ""
        case .added: "+"
        case .removed: "−"
        }
    }

    private var changeColor: PaletteStyle {
        switch line.kind {
        case .unchanged: .palette(\.secondaryText)
        case .added: .palette(\.added)
        case .removed: .palette(\.removed)
        }
    }

    private var accessibilityLabel: String {
        let number = line.newNumber ?? line.oldNumber ?? 0
        return switch line.kind {
        case .unchanged: "Line \(number), \(line.text)"
        case .added: "Added line \(number), \(line.text)"
        case .removed: "Removed line \(number), \(line.text)"
        }
    }
}
