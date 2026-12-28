import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The files of one pane in one continuous scroll. Drag across lines to mark them, or move with
/// the keyboard.
struct DiffView: View {
    let review: Review
    let pane: ReadingPane

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.bottomInset) private var bottomInset
    @Environment(\.accessibilityVoiceOverEnabled) private var usesVoiceOver

    @State private var lines = LineMap()
    @State private var bar = SteadyScrollBar()
    @State private var visible = CGRect.zero
    @State private var height: CGFloat = 0
    /// While fingers move the view it may go past the end, and springs back on its own.
    @State private var isAtRest = true
    @State private var position = ScrollPosition()
    /// How far down the view the cursor goes once the lines there have been drawn. Not a place in
    /// the content: that changes while lines nobody has seen yet are measured.
    @State private var goal: CGFloat?
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(reader.files(in: pane)) { file in
                        FileSection(review: review, file: file, pane: pane, lines: lines)
                    }
                }
                .tracksLines()
                .gesture(marking, isEnabled: reader.carried == nil)
                // Reviews are read beside the agent, so the click that brings the window forward counts.
                .allowsWindowActivationEvents(true)
                .padding(.bottom, bottomInset + DiffRuler.bottomMargin)
                .slimScrollBar(bar.scroller)
            }
            .modifier(SteadyScrolling(review: review, pane: pane, lines: lines, bar: bar, scroll: scroll, position: $position))
            .onScrollGeometryChange(for: CGRect.self) { geometry in
                geometry.uncoveredRect
            } action: { old, rect in
                visible = rect
                if isAtRest, height > 0, rect.minY > 0, rect.maxY > height + 1 { position.scrollTo(edge: .bottom) }
                if old.width > 0, old.width != rect.width { keepPlace(in: scroll) }
                if goal != nil { Task { reachGoal() } }
                // Not with `onChange`, which would go through every file again with each frame.
                if old.minY != rect.minY, isScrolledByHand { followScroll() }
            }
            .onScrollGeometryChange(for: CGFloat.self, of: \.contentSize.height) { height = $1 }
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase in
                isAtRest = phase == .idle
                if isAtRest { followScroll() }
            }
            .onChange(of: codeStyle) { Task { keepPlace(in: scroll) } }
            // Lines came in above or went, as when whitespace is hidden.
            .onChange(of: reader.pullRequest.files) { Task { keepPlace(in: scroll) } }
            .modifier(Following(pane: pane, jump: { bring($0, into: scroll) }, cursor: { if usesVoiceOver, isFocused { readCursor() } }))
        }
        .background(.palette(\.background))
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .readsKeys(when: !session.isWriting) { session.perform(key: $0) }
        .onAppear {
            pane.cursorOnScreen = cursorOnScreen
            pane.scrollHalfScreens = scrollHalfScreens
            pane.topOnScreen = topOnScreen
            takeKeyboard()
        }
        .onDisappear {
            pane.cursorOnScreen = { $0 }
            pane.scrollHalfScreens = { _ in }
            pane.topOnScreen = { nil }
        }
        .onChange(of: hasKeyboard) { takeKeyboard() }
        // A popover takes the keyboard with it when it closes.
        .onReceive(NotificationCenter.default.publisher(for: NSPopover.didCloseNotification)) { _ in takeKeyboard() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Diff")
        .onChange(of: isFocused) { _, isFocused in if isFocused { reader.focus(pane) } }
    }

    // MARK: Keyboard

    /// The focused pane has the keyboard unless something over it is being typed in.
    private var hasKeyboard: Bool {
        reader.focusedPane === pane && !reader.isInFileList && !session.isWriting && session.panel == nil && session.interruption == nil
    }

    /// Only ever takes it. Giving it up here would take it from whatever just asked for it. And it
    /// waits a moment: a field that closes still hands the keyboard to the window after this.
    private func takeKeyboard() {
        Task { if hasKeyboard { isFocused = true } }
    }

    private func readCursor() {
        guard let cursor = pane.cursor else { return }
        let lines = reader.pullRequest.file(at: cursor.path)?.hunks.lazy.flatMap(\.lines)
        let line = lines?.first { $0.id == cursor.position }
        AccessibilityNotification.Announcement(line?.accessibilityLabel ?? cursor.path).post()
    }

    private func cursorOnScreen(_ cursor: DiffCursor?) -> DiffCursor? {
        if let cursor {
            // A folded file has no line to look for.
            guard let position = cursor.position else { return cursor }
            if let frame = lines.frame(of: .init(path: cursor.path, position: position)), readable.intersects(frame) {
                return cursor
            }
        }
        return lines.place(under: readable.minY).map { DiffCursor(path: $0.path, position: $0.position) } ?? cursor
    }

    /// What to come back to when another tab shows here for a while.
    private func topOnScreen() -> ReadingPane.Sight? {
        guard let place = lines.place(under: readable.minY), let frame = lines.frame(of: place) else { return nil }
        let share = (frame.minY - visible.minY) / max(1, visible.height - frame.height)
        return .init(cursor: DiffCursor(path: place.path, position: place.position), share: share)
    }

    // MARK: Scrolling

    /// What can be read: below the header that sticks to the top.
    private var readable: CGRect {
        visible.divided(atDistance: WindowLayout.headerHeight, from: .minYEdge).remainder
    }

    /// The first line in view, to come back to when the pane changes width and lines wrap anew.
    @State private var topLine: LineMap.Place?
    @State private var isScrolledByHand = true
    @State private var settling: Task<Void, Never>?

    private func followScroll() {
        isScrolledByHand = true
        // Lines say where they went after this.
        Task {
            guard isScrolledByHand else { return }
            topLine = lines.place(under: readable.minY)
            pane.path = topLine?.path ?? pane.path
        }
    }

    /// Scrolling that nobody did by hand says nothing about what is being read, until it is over.
    private func settle() {
        isScrolledByHand = false
        settling?.cancel()
        settling = Task {
            guard (try? await Task.sleep(for: .milliseconds(80))) != nil else { return }
            topLine = lines.place(under: readable.minY)
            isScrolledByHand = true
        }
    }

    /// Counts in points and not in lines, so nothing is skipped where lines wrap or a comment
    /// is long. The cursor keeps its height on screen, and goes on to the end when scrolling can't.
    private func scrollHalfScreens(_ count: Int) {
        let clear = readable.divided(atDistance: bottomInset, from: .maxYEdge).remainder
        let line = pane.cursorOnScreen(pane.cursor).flatMap { cursor in
            cursor.position.flatMap { lines.frame(of: .init(path: cursor.path, position: $0)) }
        }
        let distance = CGFloat(count) * clear.height / 2
        let top = min(max(visible.minY + distance, 0), max(0, height - visible.height))

        // Not at the very edge, where all there is to see of a line may be a sliver.
        let edge = min(codeStyle.size, clear.height / 2)
        let place = min(max(line?.midY ?? clear.minY, clear.minY + edge), clear.maxY - edge)
        goal = place + distance - top
        if abs(top - visible.minY) < 1 { return reachGoal() }
        settle()
        position.scrollTo(y: top)
    }

    private func reachGoal() {
        guard let goal = goal.map({ $0 + visible.minY }) else { return }
        self.goal = nil
        let side = pane.cursor?.side ?? .new
        let x = reader.isSplitDiff ? visible.width * (side == .old ? 0.25 : 0.75) : nil

        // Without a line there are only folded files, a header each.
        guard let place = lines.place(at: goal, x: x) else { return reader.move(.lines(goal < visible.midY ? -5 : 5)) }
        reader.place(DiffCursor(path: place.path, position: place.position, side: side), in: pane)
        session.followCursor()
    }

    private func keepPlace(in scroll: ScrollViewProxy) {
        guard let topLine else { return }
        settle()
        let row = reader.pullRequest.file(at: topLine.path)?.row(of: topLine.position, isSplit: reader.isSplitDiff)
        let top = UnitPoint(x: 0, y: WindowLayout.headerHeight / max(1, visible.height))
        scroll.scrollTo(DiffPlace(path: topLine.path, row: row), anchor: top)
    }

    private func bring(_ jump: ReadingPane.Jump, into scroll: ScrollViewProxy) {
        let file = reader.pullRequest.file(at: jump.cursor.path)
        let row = jump.cursor.position.flatMap { file?.row(of: $0, isSplit: reader.isSplitDiff) }

        // Nothing slides: a jump comes from a key or a click on a name, many times a minute.
        settle()
        switch jump.placement {
        case .top:
            let place = DiffPlace(path: jump.cursor.path, row: nil)
            scroll.scrollTo(place, anchor: .top)
            // Files that fold with the same key are only out of the way the second time.
            Task { scroll.scrollTo(place, anchor: .top) }
        case .middle:
            let place = DiffPlace(path: jump.cursor.path, row: row)
            scroll.scrollTo(place, anchor: .center)
            // A line that wasn't there yet, as after a very long comment, is only found the second time.
            Task { scroll.scrollTo(place, anchor: .center) }
        case .back(let share):
            let place = DiffPlace(path: jump.cursor.path, row: row)
            scroll.scrollTo(place, anchor: UnitPoint(x: 0, y: share))
            Task { scroll.scrollTo(place, anchor: UnitPoint(x: 0, y: share)) }
        case .anywhere:
            bringNearest(jump.cursor, row: row, into: scroll)
        }
    }

    /// Scrolls just enough, and leaves a few lines beyond the cursor.
    private func bringNearest(_ cursor: DiffCursor, row: DiffRow.ID?, into scroll: ScrollViewProxy) {
        let place = DiffPlace(path: cursor.path, row: row)
        guard
            let position = cursor.position,
            let frame = lines.frame(of: .init(path: cursor.path, position: position))
        else { return scroll.scrollTo(place, anchor: .center) }

        let room = min(codeStyle.size * 1.6 * 4, readable.height / 4)
        if frame.minY - room < readable.minY {
            let top = (WindowLayout.headerHeight + room) / max(1, visible.height)
            scroll.scrollTo(place, anchor: UnitPoint(x: 0, y: top))
        } else if frame.maxY + room > readable.maxY - bottomInset {
            let bottom = (visible.height - bottomInset - room) / max(1, visible.height)
            scroll.scrollTo(place, anchor: UnitPoint(x: 0, y: bottom))
        }
    }

    // MARK: Marking

    /// A click marks one line; dragging, or clicking again with Shift, marks up to there.
    private var marking: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(LineMap.space))
            .onChanged { drag in
                reader.focus(pane)
                // Not from the header, which carries the pane.
                guard !session.isWriting, drag.startLocation.y > readable.minY else { return }
                isFocused = true
                reader.isMarking = false

                // A drag stays on the side of the diff it started on.
                let x = reader.isSplitDiff ? drag.startLocation.x : nil
                let isExtending = NSEvent.modifierFlags.contains(.shift)
                guard let start = lines.place(at: drag.startLocation.y, x: x) else { return }

                if !isExtending { markup.mark(start.position, in: start.path, extending: false) }
                if let end = lines.place(at: drag.location.y, x: x, in: start.path) {
                    markup.mark(end.position, in: start.path, extending: true)
                    reader.place(DiffCursor(path: end.path, position: end.position, side: side(at: x)), in: pane)
                }
            }
    }

    private func side(at x: CGFloat?) -> Motion.Side {
        x.map { $0 < visible.width / 2 ? .old : .new } ?? .new
    }
}

/// Goes where the pane goes. Apart from the diff, so that a key doesn't go through every file again.
private struct Following: ViewModifier {
    let pane: ReadingPane
    let jump: (ReadingPane.Jump) -> Void
    let cursor: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: pane.jump, initial: true) { if let place = pane.jump { jump(place) } }
            .onChange(of: pane.cursor) { cursor() }
    }
}
