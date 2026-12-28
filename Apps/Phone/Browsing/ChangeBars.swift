import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// The shape of some code, a bar for each line. With more lines than fit it leaves some out.
struct ChangeBars: View, Equatable {
    let lines: [DiffLine]

    @Environment(\.palette) private var palette

    nonisolated static func == (one: Self, other: Self) -> Bool { one.lines == other.lines }

    var body: some View {
        Canvas { [palette, lines] context, size in
            guard !lines.isEmpty else { return }
            let shown = min(lines.count, max(1, Int(size.height / 3)))
            let pitch = min(size.height / CGFloat(shown), 5)
            // As wide as most code is.
            let column = size.width / 60

            for row in 0..<shown {
                let line = lines[row * lines.count / shown]
                let indent = line.text.prefix { $0 == " " || $0 == "\t" }.count
                let length = line.text.count - indent
                guard length > 0 else { continue }
                let left = min(CGFloat(indent) * column, size.width * 0.5)
                let bar = CGRect(
                    x: left, y: CGFloat(row) * pitch,
                    width: max(2, min(CGFloat(length) * column, size.width - left)), height: min(2.6, pitch * 0.6)
                )
                let color: Color = switch line.kind {
                case .added: Color(palette.added).opacity(0.85)
                case .removed: Color(palette.removed).opacity(0.85)
                case .unchanged: Color(palette.secondaryText).opacity(0.4)
                }
                context.fill(Path(roundedRect: bar, cornerRadius: bar.height / 2), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
