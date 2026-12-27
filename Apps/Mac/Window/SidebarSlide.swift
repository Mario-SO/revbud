import DesignSystem
import SwiftUI

/// Where the sidebar and the panes are while the sidebar comes or goes. Both read it from here, so
/// they move as one, and turn around as one when it is shown and hidden in quick succession.
struct SidebarSlide: Equatable {
    /// How far the left edge of the panes is from where it is going to be.
    var panesShift: CGFloat = 0
    /// How much of the sidebar has come out, from 0 to 1.
    var sidebar: CGFloat = 1
}

extension EnvironmentValues {
    @Entry var sidebarSlide = SidebarSlide()
    /// How much wider a pane's outline is than what is in it, while the outline is moving.
    @Entry var spareWidth: CGFloat = 0
}

/// Everything in the window is laid out once, for where it is going to be. Only what reads
/// `sidebarSlide` is looked at again on every frame.
struct SlidesSidebar: ViewModifier, Animatable {
    /// Where the panes begin.
    var panesEdge: CGFloat
    var sidebar: CGFloat
    private let goal: AnimatablePair<CGFloat, CGFloat>

    init(panesEdge: CGFloat, isSidebarInSight: Bool) {
        self.panesEdge = panesEdge
        sidebar = isSidebarInSight ? 1 : 0
        goal = AnimatablePair(panesEdge, sidebar)
    }

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(panesEdge, sidebar) }
        set { (panesEdge, sidebar) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        content
            .transaction(value: goal) { $0.animation = nil }
            .environment(\.sidebarSlide, SidebarSlide(panesShift: panesEdge - goal.first, sidebar: sidebar))
    }
}

extension View {
    /// For the sidebar itself: slides it out of the window's left edge.
    func slidesWithSidebar(width: CGFloat) -> some View { modifier(SlidingSidebar(width: width)) }

    /// For what is in the middle of the panes.
    func staysAmidPanes() -> some View { modifier(AmidPanes()) }

    /// For the buttons on the right of a pane, which would be cut off while it is getting wider.
    func staysAtPaneEdge() -> some View { modifier(AtPaneEdge()) }
}

private struct SlidingSidebar: ViewModifier {
    let width: CGFloat
    @Environment(\.sidebarSlide) private var slide

    func body(content: Content) -> some View {
        content
            .offset(x: (slide.sidebar - 1) * width)
            .opacity(slide.sidebar)
    }
}

private struct AmidPanes: ViewModifier {
    @Environment(\.sidebarSlide) private var slide

    func body(content: Content) -> some View { content.offset(x: slide.panesShift / 2) }
}

private struct AtPaneEdge: ViewModifier {
    @Environment(\.spareWidth) private var spareWidth

    func body(content: Content) -> some View {
        content
            .background {
                // It passes over the file's name, but not over the line under it.
                if spareWidth < 0 { Rectangle().fill(.palette(\.background)).padding(.bottom, 1) }
            }
            .offset(x: min(0, spareWidth))
    }
}
