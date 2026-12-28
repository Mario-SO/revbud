import DesignSystem
import Reading
import Reviews
import SwiftUI

/// Every open pane, floating on the window's surface with its margin between them.
///
/// The panes are siblings however deep the layout is nested. A pane that only changes place keeps
/// its scroll position, which stacks inside stacks would lose.
struct PaneGrid: View {
    let review: Review

    @Environment(Reader.self) private var reader
    @Environment(ReadingSession.self) private var session
    @Environment(\.bottomInset) private var bottomInset

    var body: some View {
        GeometryReader { geometry in
            let bounds = CGRect(origin: .zero, size: geometry.size)
            let layout = reader.shownLayout
            let frames = layout.frames(in: bounds, gap: WindowLayout.margin, smallest: reader.smallestPane)
            let isAlone = reader.openPanes.count == 1

            ZStack(alignment: .topLeading) {
                ForEach(reader.openPanes) { pane in
                    let isFocused = pane === reader.focusedPane
                    let room = reader.isZoomed && isFocused ? bounds : frames[pane.id] ?? bounds
                    let frame = room.divided(atDistance: reader.tabsHeight, from: .minYEdge).remainder

                    PaneView(review: review, pane: pane)
                        // Only panes that reach down there have anything to stay clear of.
                        .environment(\.bottomInset, max(0, frame.maxY - bounds.maxY + bottomInset))
                        .overlay {
                            // Fading the pane itself would show the code under its header.
                            if reader.carried == .pane(pane.id) { Rectangle().fill(.palette(\.background).opacity(0.6)) }
                        }
                        .modifier(PaneFrame(
                            frame: frame, size: frame.size, room: bounds.width,
                            isFocused: !isAlone && isFocused && !reader.isInFileList && reader.carried == nil
                        ))
                        .opacity(reader.isZoomed && !isFocused ? 0 : 1)
                        .allowsHitTesting(!reader.isZoomed || isFocused)
                    // Over the pane: its scroll view reaches up under the title bar, and would take the clicks.
                    if reader.usesTabs {
                        TabStrip(review: review, pane: pane)
                            .modifier(TabsFrame(frame: room, room: bounds.width))
                            .opacity(reader.isZoomed && !isFocused ? 0 : 1)
                            .allowsHitTesting(!reader.isZoomed || isFocused)
                    }
                }
                if let carried = reader.carried, let room = reader.landingPane.flatMap({ frames[$0] }) {
                    LandingRoom(carried: carried, landing: reader.landing)
                        .frame(width: room.width, height: room.height)
                        .offset(x: room.minX, y: room.minY)
                        .transition(.opacity)
                }
                if !reader.isZoomed, reader.carried == nil {
                    let dividers = layout.dividers(in: bounds, gap: WindowLayout.margin, smallest: reader.smallestPane)
                    ForEach(dividers) { DividerHandle(divider: $0) }
                }
            }
            // Its own size, not that of panes on their way to another place.
            .frame(width: bounds.width, height: bounds.height, alignment: .topLeading)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { session.panesFrame = $0 }
        }
    }
}

/// Puts a pane in its place. When the place changes under the pointer only the pane's outline
/// moves there: its lines wrap once, for the size it is going to have, and not on every frame.
struct PaneFrame: ViewModifier, Animatable {
    var frame: CGRect
    let size: CGSize
    /// How wide all panes are together, for them to share what the sidebar takes or gives.
    var room: CGFloat = 0
    let isFocused: Bool

    @Environment(\.sidebarSlide) private var slide

    nonisolated var animatableData: CGRect.AnimatableData {
        get { frame.animatableData }
        set { frame.animatableData = newValue }
    }

    func body(content: Content) -> some View {
        let frame = room > 0 ? frame.shifted(by: slide.panesShift, in: room) : frame

        content
            .environment(\.spareWidth, frame.width - size.width)
            .frame(width: size.width, height: size.height)
            .transaction(value: size) { $0.animation = nil }
            .frame(width: max(0, frame.width), height: max(0, frame.height), alignment: .topLeading)
            .floatingPane(isFocused: isFocused)
            .offset(x: frame.minX, y: frame.minY)
    }
}

/// Puts the tabs of a pane over it, and keeps them there while the sidebar comes or goes.
private struct TabsFrame: ViewModifier {
    let frame: CGRect
    /// How wide all panes are together.
    let room: CGFloat

    @Environment(\.sidebarSlide) private var slide

    func body(content: Content) -> some View {
        let frame = room > 0 ? frame.shifted(by: slide.panesShift, in: room) : frame

        content
            .frame(width: max(0, frame.width))
            .offset(x: frame.minX, y: frame.minY)
    }
}

private extension CGRect {
    /// Its place while the left edge of all panes is `shift` away from where it is going to be, and
    /// their right edge already there.
    func shifted(by shift: CGFloat, in room: CGFloat) -> CGRect {
        let left = minX + shift * (1 - minX / room)
        let right = maxX + shift * (1 - maxX / room)
        return CGRect(x: left, y: minY, width: right - left, height: height)
    }
}

/// The gap between two panes. Drag it to resize them, or click twice to make them equal.
private struct DividerHandle: View {
    let divider: PaneLayout.Divider

    @Environment(Reader.self) private var reader
    @State private var isHovered = false
    /// Its share when the drag began. Measured from there, the divider stays under the pointer.
    @State private var start: Double?

    var body: some View {
        let isRow = divider.axis == .horizontal

        Capsule()
            .fill(.palette(\.text).opacity(isHovered || start != nil ? 0.35 : 0))
            .frame(width: isRow ? 3 : 36, height: isRow ? 36 : 3)
            .frame(width: divider.frame.width, height: divider.frame.height)
            // Easier to hit than the gap is wide.
            .contentShape(Rectangle().inset(by: -3))
            .onHover { isHovered = $0 }
            .pointerStyle(isRow ? .columnResize : .rowResize)
            .keepsWindowStill()
            .gesture(resizing)
            .onTapGesture(count: 2) { reader.makePanesEqual() }
            .offset(x: divider.frame.minX, y: divider.frame.minY)
            .accessibilityHidden(true)
    }

    private var resizing: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { drag in
                let isRow = divider.axis == .horizontal
                let length = max(1, divider.length)
                let start = start ?? divider.share
                self.start = start
                reader.place(
                    divider,
                    at: start + (isRow ? drag.translation.width : drag.translation.height) / length,
                    snapping: 6 / length
                )
            }
            .onEnded { _ in start = nil }
    }
}
