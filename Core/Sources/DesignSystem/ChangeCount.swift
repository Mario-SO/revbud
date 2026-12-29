import SwiftUI

/// `+12 −3`
public struct ChangeCount: View {
    private let additions: Int
    private let deletions: Int
    private let font: Font

    public init(additions: Int, deletions: Int, font: Font = .caption) {
        self.additions = additions
        self.deletions = deletions
        self.font = font
    }

    public var body: some View {
        HStack(spacing: 5) {
            if additions > 0 { Text("+\(additions)").foregroundStyle(.palette(\.added)) }
            if deletions > 0 { Text("−\(deletions)").foregroundStyle(.palette(\.removed)) }
        }
        .font(font.monospacedDigit())
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityHidden(additions + deletions == 0)
    }

    private var label: Text {
        let added = Text("^[\(additions) line](inflect: true) added")
        let removed = Text("^[\(deletions) line](inflect: true) removed")

        return if deletions == 0 { added } else if additions == 0 { removed } else { Text("\(added), \(removed)") }
    }
}
