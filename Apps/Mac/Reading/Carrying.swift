import DesignSystem
import Reading
import SwiftUI

extension View {
    /// Lets the pointer pick something up here and carry it to a pane.
    ///
    /// - Parameter carried: What there is to pick up at a point in the window, if anything.
    func carries(_ carried: @escaping (_ start: CGPoint) -> Carried?) -> some View {
        modifier(Carries(carried: carried))
    }
}

/// revbud's own dragging instead of the system's, which says too little about where the pointer
/// is and when it lets go for everything else to make room.
private struct Carries: ViewModifier {
    let carried: (CGPoint) -> Carried?

    @Environment(ReadingSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    /// Resets itself however the drag ends.
    @GestureState private var isDown = false
    @State private var hasPickedUp = false
    @State private var escape: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($isDown) { _, isDown, _ in isDown = true }
                    .onChanged(move)
                    .onEnded { _ in session.letGo() }
            )
            .onChange(of: isDown) { if !isDown { finish() } }
            .onDisappear(perform: finish)
    }

    private func move(_ drag: DragGesture.Value) {
        let picked = hasPickedUp ? session.reader.carried : carried(drag.startLocation)
        if !hasPickedUp { escape = Task { await waitForEscape() } }
        hasPickedUp = true
        // Once Escape has put it back, the rest of the drag is nothing.
        if let picked { session.carry(picked, to: drag.location, animation: animation) }
    }

    private func finish() {
        if hasPickedUp { session.putBack(animation: animation) }
        hasPickedUp = false
        escape?.cancel()
    }

    /// While the button is down AppKit throws every key away, and reading them first would end the
    /// drag. Whether Escape is held can still be asked.
    private func waitForEscape() async {
        while !Task.isCancelled, session.reader.carried != nil {
            if CGEventSource.keyState(.combinedSessionState, key: 53) { return session.perform(.cancel) }
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private var animation: Animation? { reducesMotion ? nil : .smooth(duration: 0.18) }
}

extension ReadingSession {
    fileprivate func carry(_ carried: Carried, to point: CGPoint, animation: Animation?) {
        if reader.carried == nil { NSCursor.closedHand.push() }
        pointer = point

        let landing = reader.layout.landing(
            at: CGPoint(x: point.x - panesFrame.minX, y: point.y - panesFrame.minY),
            in: CGRect(origin: .zero, size: panesFrame.size),
            gap: WindowLayout.margin, header: WindowLayout.headerHeight,
            tabs: reader.tabsHeight, smallest: reader.smallestPane
        ) { pane, x in place(at: x, amongTabsOf: pane, carrying: carried.path) }
        guard landing != reader.landing || reader.carried == nil else { return }
        withAnimation(animation) { reader.carry(carried, to: landing) }
    }

    /// The place among a pane's tabs that the pointer is over, once what it carries is one of them.
    private func place(at x: Double, amongTabsOf id: PaneLayout.PaneID, carrying path: String?) -> Int? {
        guard let paths = reader.pane(id)?.tabs.paths, let path else { return nil }
        let width = tabWidths[id] ?? 0
        guard x < width else { return nil }
        let count = paths.contains(path) ? paths.count : paths.count + 1
        return TabRow(count: count, width: width).index(at: x + (tabOffsets[id] ?? 0))
    }

    /// Nothing moves here but a tab, which goes from the pointer to its place: everything else is
    /// where it was shown.
    fileprivate func letGo() {
        guard reader.carried != nil else { return }
        land()
        grip = 0.5
        NSCursor.pop()
    }

    func putBack(animation: Animation?) {
        guard reader.carried != nil else { return }
        withAnimation(animation) { reader.putBack() }
        grip = 0.5
        NSCursor.pop()
    }
}

private extension Carried {
    /// The file it is, which a pane isn't.
    var path: String? {
        switch self {
        case .file(let path), .tab(let path, _): path
        case .pane: nil
        }
    }
}

/// What is being carried, small, beside the pointer.
struct CarriedLabel: View {
    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader

    var body: some View {
        GeometryReader { geometry in
            // Among the tabs it is a tab itself.
            if let carried = reader.carried, !reader.isLandingAmongTabs {
                let window = geometry.frame(in: .global)
                let place = CGPoint(x: session.pointer.x - window.minX + 12, y: session.pointer.y - window.minY + 14)

                CarriedName(carried: carried)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .frame(maxWidth: 260)
                    .fixedSize()
                    .background(.palette(\.raised), in: .rect(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.palette(\.text).opacity(0.14)) }
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                    .visualEffect { label, geometry in
                        label.offset(
                            x: min(place.x, window.width - geometry.size.width - 12),
                            y: min(place.y, window.height - geometry.size.height - 12)
                        )
                    }
                    // The pointer is followed as it is, whatever else is moving.
                    .transaction { $0.animation = nil }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The room what is carried would take. A file has no pane there yet, so it shows its name.
struct LandingRoom: View {
    let carried: Carried
    let landing: PaneLayout.Landing?

    @Environment(Reader.self) private var reader

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

        shape
            .fill(.palette(\.text).opacity(0.07))
            .strokeBorder(.palette(\.text).opacity(0.55), lineWidth: 2)
            .background { shape.fill(.palette(\.background).opacity(isNew ? 1 : 0)) }
            .overlay { if isNew { CarriedName(carried: carried).padding(20) } }
            .allowsHitTesting(false)
    }

    private var isNew: Bool {
        switch (carried, landing) {
        case (.pane, _), (_, .on), (_, .among), (_, nil): false
        case (.file, _): true
        // The only tab of a pane takes the pane along.
        case (.tab, _): reader.landingPane.flatMap(reader.pane) == nil
        }
    }
}

private struct CarriedName: View {
    let carried: Carried

    @Environment(Reader.self) private var reader

    var body: some View {
        HStack(spacing: 6) {
            if let path {
                FileIcon(path: path)
                Text(path.split(separator: "/").last.map(String.init) ?? path)
            }
        }
        .font(.system(size: 12.5))
        .foregroundStyle(.palette(\.text))
        .lineLimit(1)
        .truncationMode(.middle)
    }

    private var path: String? {
        switch carried {
        case .file(let path), .tab(let path, _): path
        case .pane(let id): reader.pane(id)?.path
        }
    }
}
