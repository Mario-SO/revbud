import DesignSystem
import PullRequests
import SwiftUI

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
