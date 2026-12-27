import DesignSystem
import SwiftUI

/// A sidebar on the window's surface, and panes floating beside it.
struct SidebarLayout<Sidebar: View, Pane: View, Tools: View>: View {
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let pane: Pane
    /// Beside the sidebar button, above the sidebar.
    @ViewBuilder let tools: Tools

    @AppStorage(SidebarPreference.isShown) private var isSidebarShown = true
    @AppStorage(SidebarPreference.width) private var width = 236.0
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var widthBeforeDrag: Double?

    var body: some View {
        HStack(spacing: 0) {
            if isSidebarShown {
                sidebar
                    .padding(.top, WindowLayout.margin + WindowLayout.headerHeight)
                    .frame(width: width)
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 2) { tools }
                            .padding(.trailing, WindowLayout.margin)
                            .frame(height: WindowLayout.topRowMiddle * 2)
                    }
                    .overlay(alignment: .trailing) { resizeHandle }
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
            pane
                .environment(\.headerInset, isSidebarShown ? 0 : WindowLayout.windowControlsWidth)
                .padding(WindowLayout.margin)
                .padding(.leading, isSidebarShown ? -WindowLayout.margin : 0)
        }
        .toolbar { toggle }
    }

    /// In the toolbar, so it stays beside the window buttons when the sidebar goes. Having a
    /// toolbar also makes AppKit centre those buttons on the top row.
    private var toggle: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            QuietButton("Toggle sidebar", systemImage: "sidebar.leading") {
                withAnimation(reducesMotion ? nil : .timingCurve(0.23, 1, 0.32, 1, duration: 0.18)) { isSidebarShown.toggle() }
            }
        }
        .sharedBackgroundVisibility(.hidden)
    }

    private var resizeHandle: some View {
        Color.clear
            .frame(width: 9)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { drag in
                        let start = widthBeforeDrag ?? width
                        widthBeforeDrag = start
                        width = min(max(start + drag.translation.width, 200), 380)
                    }
                    .onEnded { _ in widthBeforeDrag = nil }
            )
    }
}

enum SidebarPreference {
    static let isShown = "isSidebarShown"
    static let width = "sidebarWidth"

    static func show() { UserDefaults.standard.set(true, forKey: isShown) }

    static func toggle() {
        let isNowShown = UserDefaults.standard.object(forKey: isShown) as? Bool ?? true
        UserDefaults.standard.set(!isNowShown, forKey: isShown)
    }
}
