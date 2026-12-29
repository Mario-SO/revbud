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
        Button(action: action) { Label(title, systemImage: systemImage).modifier(QuietLook(isHovered: isHovered && isEnabled)) }
            .buttonStyle(.pressed)
            .opacity(isEnabled ? 1 : 0.5)
            .onHover { isHovered = $0 }
            .help(title)
    }
}

/// A menu that looks like a `QuietButton`.
struct QuietMenuStyle: MenuStyle {
    func makeBody(configuration: Configuration) -> some View { QuietMenu(configuration: configuration) }

    private struct QuietMenu: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            Menu(configuration)
                .menuIndicator(.hidden)
                .menuStyle(.button)
                .buttonStyle(Look(isHovered: isHovered))
                .onHover { isHovered = $0 }
        }
    }

    private struct Look: ButtonStyle {
        let isHovered: Bool

        func makeBody(configuration: Configuration) -> some View { configuration.label.modifier(QuietLook(isHovered: isHovered)) }
    }
}

extension MenuStyle where Self == QuietMenuStyle {
    static var quiet: QuietMenuStyle { QuietMenuStyle() }
}

/// Goes on the label and not around the button: only what is in a button can be clicked, whatever
/// lights up around it.
private struct QuietLook: ViewModifier {
    let isHovered: Bool

    func body(content: Content) -> some View {
        content
            .labelStyle(.iconOnly)
            .font(.system(size: 13))
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .frame(width: 28, height: 26)
            .background(.palette(\.text).opacity(isHovered ? 0.08 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
    }
}
