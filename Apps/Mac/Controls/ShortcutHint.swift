import SwiftUI

/// The keys for a button, written inside it.
struct ShortcutHint: View {
    let keys: String

    init(_ keys: String) {
        self.keys = keys
    }

    var body: some View {
        Text(keys)
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(.black.opacity(0.13), in: .rect(cornerRadius: 5))
            .accessibilityHidden(true)
    }
}
