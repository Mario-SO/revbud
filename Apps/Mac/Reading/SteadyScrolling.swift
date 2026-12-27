import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The scroll bar of a diff. It goes by heights worked out ahead, because the scroll view only
/// knows those of the rows it has drawn.
final class SteadyScrollBar {
    fileprivate(set) lazy var scroller = SteadyScroller()
    fileprivate var heights = DiffHeights()
    fileprivate var visible = CGRect.zero
    fileprivate let ruler = DiffRuler()
    private var update: Task<Void, Never>?

    /// Waits until the rows have said where they went.
    fileprivate func follow(_ lines: LineMap) {
        guard update == nil else { return }
        update = Task {
            update = nil
            show(lines)
        }
    }

    private func show(_ lines: LineMap) {
        guard visible.height > 0 else { return }
        guard heights.total > visible.height else { return scroller.show(0, share: 1) }
        guard let progress = heights.progress(of: visible.minY...visible.maxY, drawn: lines.rows) else { return }
        scroller.show(progress, share: visible.height / heights.total)
    }

    /// Scrolls to a row and not to a height, which is only certain where rows are drawn.
    fileprivate func scroll(to progress: Double, by scroll: ScrollViewProxy, or position: (Edge) -> Void) {
        if progress <= 0 { return position(.top) }
        if progress >= 1 { return position(.bottom) }
        guard let spot = heights.spot(at: progress) else { return }

        // An anchor is a point of the row and of the view at once. In a row nearly as tall as the
        // view there is only one that keeps to the row.
        let room = visible.height - spot.rowHeight
        let anchor = room > visible.height / 4
            ? (progress * visible.height - spot.distance) / room
            : min(max(spot.distance / spot.rowHeight, 0), 1)
        scroll.scrollTo(spot.place, anchor: UnitPoint(x: 0, y: anchor))
    }
}

struct SteadyScrolling: ViewModifier {
    let review: Review
    let pane: ReadingPane
    let lines: LineMap
    let bar: SteadyScrollBar
    let scroll: ScrollViewProxy
    @Binding var position: ScrollPosition

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(ReviewDesk.self) private var desk
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.isPaneNarrow) private var isPaneNarrow
    @Environment(\.bottomInset) private var bottomInset
    @Environment(\.fontResolutionContext) private var fonts
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        let files = reader.files(in: pane)
        let hidden = session.commentsOnGitHub
        let page = DiffRuler.Page(
            files: files,
            folded: Set(files.map(\.path).filter { reader.isFolded($0, in: pane) }),
            comments: review.comments.filter { !hidden.contains($0.id) },
            draft: session.writingPane == pane.id ? markup.draft : nil,
            discussions: showsDiscussions ? desk.conversation?.discussions.filter(\.isInDiff) ?? [] : [],
            toggledMessages: session.toggledMessages,
            style: codeStyle,
            width: width,
            isNarrow: isPaneNarrow,
            bottom: bottomInset + DiffRuler.bottomMargin
        )

        content
            .onScrollGeometryChange(for: [CGRect].self) { geometry in
                [geometry.uncoveredRect, CGRect(origin: .zero, size: geometry.contentSize)]
            } action: { _, rects in
                bar.visible = rects[0]
                width = rects[0].width
                bar.follow(lines)
            }
            .onChange(of: page, initial: true) {
                guard page.width > 0 else { return }
                bar.heights = bar.ruler.heights(of: page, font: codeStyle.font.resolve(in: fonts).ctFont)
                bar.follow(lines)
            }
            .onAppear {
                bar.scroller.drag = { [weak bar, scroll, $position] progress in
                    bar?.scroll(to: progress, by: scroll) { $position.wrappedValue.scrollTo(edge: $0) }
                }
            }
    }
}

extension ScrollGeometry {
    /// What is in view, without the strip at the top that lies under the edge of the window. Headers
    /// stick below it, and scrolling to a place counts from there.
    nonisolated var uncoveredRect: CGRect {
        visibleRect.divided(atDistance: contentInsets.top, from: .minYEdge).remainder
    }
}
