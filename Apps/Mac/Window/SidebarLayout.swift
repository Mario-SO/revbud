import Combine
import DesignSystem
import SwiftUI

/// A sidebar on the window's surface, and panes floating beside it.
///
/// The sidebar holds every control of the window, its own button included. Hidden, it takes them
/// all along and the panes have the window to themselves. Pointing at the window's left edge
/// slides it over them for as long as the pointer stays.
///
/// However it is shown or hidden, by its button, a key, a menu or the palette, only the preference
/// changes. The motion is here, so it is the same for all of them.
struct SidebarLayout<Sidebar: View, Pane: View, Tools: View>: View {
    /// Keeps a sidebar that was only pointed at from leaving, as while someone types in it.
    let isInUse: Bool
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let pane: Pane
    /// Beside the sidebar button, above the sidebar.
    @ViewBuilder let tools: Tools

    @AppStorage(SidebarPreference.isShown) private var isSidebarShown = true
    @AppStorage(SidebarPreference.width) private var width = 236.0
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var widthBeforeDrag: Double?
    /// Whether the hidden sidebar lies over the panes for now.
    @State private var isPeeking = false
    /// Whether the pointer is where it brings the hidden sidebar, or keeps it.
    @State private var isPointedAt = false
    /// A menu or a popover takes the pointer out of the sidebar it belongs to.
    @State private var isMenuOpen = false

    var body: some View {
        ZStack(alignment: .leading) {
            pane
                .padding(WindowLayout.margin)
                .padding(.leading, isSidebarShown ? width - WindowLayout.margin : 0)
            // Always there, only out of sight: making the whole list of files would hold up the
            // start of the motion.
            column
                .disabled(!isInSight)
                .accessibilityHidden(!isInSight)
                .slidesWithSidebar(width: width)
        }
        .modifier(SlidesSidebar(panesEdge: isSidebarShown ? width : WindowLayout.margin, isSidebarInSight: isInSight))
        .animation(motion, value: [isSidebarShown, isPeeking])
        .coversWindowButtons(!isInSight)
        .onContinuousHover { phase in
            let reach = isPeeking ? width + WindowLayout.margin : WindowLayout.margin
            let isPointedAt = if case .active(let point) = phase { point.x <= reach } else { false }
            if self.isPointedAt != isPointedAt { self.isPointedAt = isPointedAt }
        }
        .onChange(of: isSidebarShown) {
            isPeeking = false
            // Hidden with a key, it stays away until the pointer moves to the edge.
            isPointedAt = false
        }
        .task(id: shouldPeek) { await peek(shouldPeek) }
        .onReceive(Self.notifications(NSPopover.willShowNotification, NSMenu.didBeginTrackingNotification)) { _ in isMenuOpen = true }
        .onReceive(Self.notifications(NSPopover.didCloseNotification, NSMenu.didEndTrackingNotification)) { _ in isMenuOpen = false }
    }

    private var isInSight: Bool { isSidebarShown || isPeeking }

    private var column: some View {
        sidebar
            .padding(.top, WindowLayout.margin + WindowLayout.headerHeight)
            .frame(width: width)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 0) {
                    toggle
                    tools
                }
                .padding(.trailing, WindowLayout.margin)
                .frame(height: WindowLayout.topRowMiddle * 2)
            }
            .background {
                if isPeeking {
                    // Kept open or let go, it hides the panes until they are out from under it.
                    overPanes.transition(.asymmetric(insertion: .identity, removal: .opacity.animation(motion?.delay(0.2))))
                }
            }
            .overlay(alignment: .trailing) { resizeHandle }
    }

    /// What the sidebar lies on while it is over the panes. Nothing in it moves for that.
    private var overPanes: some View {
        UnevenRoundedRectangle(bottomTrailingRadius: 12, topTrailingRadius: 12, style: .continuous)
            .fill(.palette(\.surface))
            .stroke(.palette(\.text).opacity(0.12))
            .shadow(color: .black.opacity(0.25), radius: 16, x: 2)
            // Clicks between its controls are not for the code under it.
            .contentShape(.rect)
            .onTapGesture {}
    }

    private var toggle: some View {
        QuietButton(
            isSidebarShown ? "Hide sidebar (\(keys)). Point at the left edge to see it." : "Keep sidebar open (\(keys))",
            systemImage: "sidebar.leading"
        ) {
            SidebarPreference.toggle()
        }
    }

    private var keys: String { WindowCommand.toggleSidebar.keys }

    /// A spring, because it turns around from where it is, at the speed it has. Without a bounce, and
    /// 96% there after 200 ms, so whoever pressed the key is not kept waiting.
    private var motion: Animation? { reducesMotion ? nil : .smooth(duration: 0.25) }

    // MARK: Pointing at the edge

    private var shouldPeek: Bool { !isSidebarShown && (isPointedAt || (isPeeking && (isInUse || isMenuOpen))) }

    /// Waits a moment, so that passing by the edge does nothing and slipping off it is forgiven.
    private func peek(_ isPeeking: Bool) async {
        guard
            self.isPeeking != isPeeking,
            (try? await Task.sleep(for: .milliseconds(isPeeking ? 60 : 250))) != nil
        else { return }
        self.isPeeking = isPeeking
    }

    private static func notifications(_ one: Notification.Name, _ other: Notification.Name) -> some Publisher<Notification, Never> {
        NotificationCenter.default.publisher(for: one).merge(with: NotificationCenter.default.publisher(for: other))
    }

    private var resizeHandle: some View {
        Color.clear
            .frame(width: 9)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .keepsWindowStill()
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
