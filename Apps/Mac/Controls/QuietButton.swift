import DesignSystem
import SwiftUI

/// An icon with no background until the pointer is over it.
struct QuietButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .opacity(isEnabled ? 1 : 0.5)
            .frame(width: 28, height: 26)
            .background(.palette(\.text).opacity(isHovered && isEnabled ? 0.08 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
            .onHover { isHovered = $0 }
            .help(title)
    }
}
