import SwiftUI

/// `+12 −3`
public struct ChangeCount: View {
    private let additions: Int
    private let deletions: Int

    public init(additions: Int, deletions: Int) {
        self.additions = additions
        self.deletions = deletions
    }

    public var body: some View {
        HStack(spacing: 5) {
            if additions > 0 { Text("+\(additions)").foregroundStyle(.palette(\.added)) }
            if deletions > 0 { Text("−\(deletions)").foregroundStyle(.palette(\.removed)) }
        }
        .font(.caption.monospacedDigit())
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
