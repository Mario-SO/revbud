import Appearance
import DesignSystem
import SwiftUI

/// The window is one flat surface. The sidebar lies directly on it, and what is being read
/// floats above it in a pane, with the same margin on every side and no title bar.
enum WindowLayout {
    static let margin: CGFloat = 8
    static let headerHeight: CGFloat = 36
    /// The middle of the top row, shared by the window buttons, the tools and the pane's header.
    static let topRowMiddle = margin + headerHeight / 2
    /// Room for the window buttons and the sidebar button beside them.
    static let windowControlsWidth: CGFloat = 136
}

extension View {
    func floatingPane() -> some View {
        modifier(FloatingPane())
    }
}

private struct FloatingPane: ViewModifier {
    @Environment(\.palette) private var palette

    private let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

    func body(content: Content) -> some View {
        content
            .background(.palette(\.background))
            .clipShape(shape)
            .overlay { shape.strokeBorder(.palette(\.text).opacity(palette.isDark ? 0.09 : 0.07)) }
            .background {
                shape
                    .fill(.palette(\.background))
                    .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.10), radius: 7, y: 1)
            }
    }
}

extension EnvironmentValues {
    /// How far a pane's header stays clear of the window's controls when it runs under them.
    @Entry var headerInset: CGFloat = 0
}
