import Appearance
import DesignSystem
import SwiftUI

/// The window is one flat surface. The sidebar lies directly on it, and what is being read
/// floats above it in a pane, with the same margin on every side and no title bar.
enum WindowLayout {
    static let margin: CGFloat = 8
    static let headerHeight: CGFloat = 36
    /// The tabs over a pane, and the gap between the two. The tabs are in line with the sidebar's
    /// tools.
    static let tabHeight: CGFloat = 32
    static let tabsHeight: CGFloat = headerHeight + 4
    /// The middle of the top row, shared by the window buttons, the tools and the pane's header.
    static let topRowMiddle = margin + headerHeight / 2
    /// Room for the window buttons.
    static let windowControlsWidth: CGFloat = 80
    /// Room for the file's name and a few words of code.
    static let smallestPane = CGSize(width: 180, height: 100)
}

extension View {
    /// - Parameter isFocused: Outlines the pane that has the keyboard, where there are several.
    func floatingPane(isFocused: Bool = false) -> some View {
        modifier(FloatingPane(isFocused: isFocused))
    }
}

private struct FloatingPane: ViewModifier {
    let isFocused: Bool

    @Environment(\.palette) private var palette

    private let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

    func body(content: Content) -> some View {
        content
            .background(.palette(\.background))
            .clipShape(shape)
            .overlay { shape.strokeBorder(.palette(\.text).opacity(outline)).allowsHitTesting(false) }
            .background {
                shape
                    .fill(.palette(\.background))
                    .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.10), radius: 7, y: 1)
            }
    }
}

private extension FloatingPane {
    /// Strong enough to find the focused pane in the palettes with the softest text.
    var outline: Double {
        switch (isFocused, palette.isDark) {
        case (true, true): 0.5
        case (true, false): 0.75
        case (false, true): 0.09
        case (false, false): 0.07
        }
    }
}

extension EnvironmentValues {
    /// How far a pane's header stays clear of the pane's own buttons.
    @Entry var headerTrailingInset: CGFloat = 0
    /// How much of the bottom the bar and the notices cover.
    @Entry var bottomInset: CGFloat = 0
    @Entry var isPaneNarrow = false
}
