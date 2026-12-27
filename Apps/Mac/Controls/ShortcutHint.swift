import DesignSystem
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

/// Keys drawn as key caps, wherever keys are listed. Keys held together share a cap, and keys
/// pressed one after the other have their own: `⇧⌘D` is one, `gg` is two.
struct KeyCaps: View {
    private let caps: [String]

    init(_ keys: String) {
        caps = Self.caps(in: keys)
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(caps.indices, id: \.self) { index in
                Text(caps[index])
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(.horizontal, 5)
                    .frame(minWidth: 19, minHeight: 19)
                    .background(.palette(\.text).opacity(0.07), in: .rect(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.palette(\.text).opacity(0.1)) }
            }
        }
        .fixedSize()
        .accessibilityElement()
        .accessibilityLabel(caps.joined(separator: ", "))
    }

    private static func caps(in keys: String) -> [String] {
        var caps: [String] = []
        var held = ""

        for key in keys where key != " " {
            held.append(key)
            if !"⌃⌥⇧⌘".contains(key) {
                caps.append(held)
                held = ""
            }
        }
        return caps
    }
}
