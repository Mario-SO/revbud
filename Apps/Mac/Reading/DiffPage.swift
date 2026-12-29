import Appearance
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// All the lines, on one page as tall as the diff. A few strips cover what is in view. One that
/// scrolls away is painted again on the other side, so it takes as much memory for any diff.
/// Comments, threads and what can be clicked are views that lie over the page.
final class DiffPage: NSView {
    /// The colours and typefaces of a page.
    struct Paper: Equatable {
        let palette: Palette
        let font: CTFont
        let numberFont: CTFont
        let contextFont: CTFont
        let tabWidth: Int
    }

    struct Sight: Equatable {
        let page: DiffRuler.Page
        let paper: Paper
        let viewed: Set<String>
        let showsWholeFiles: Bool
        let trailingInset: CGFloat
        let numbers: [Comment.ID: Int]
        /// What became of the comments that are shown as GitHub has them.
        let outcomes: [Discussion.ID: String]
        /// By path, for the files that have any.
        var marks: [String: LineMarks]
        var matches: SearchMatches?
        var cursor: DiffCursor?
        /// Whether the keyboard is here.
        var isActive: Bool

        /// Whether nothing changed but what is painted over the rows, as when the cursor moves.
        func hasSameRows(as other: Sight) -> Bool {
            var other = other
            (other.marks, other.matches, other.cursor, other.isActive) = (marks, matches, cursor, isActive)
            return self == other
        }
    }

    struct Part {
        let file: ChangedFile
        let comments: [Comment]
        let draft: Markup.Draft?
        let discussions: [Discussion]
        let top: CGFloat
        let edges: [CGFloat]
        let rows: [DiffRow]
        let gutter: Gutter
        let isFolded: Bool

        var bottom: CGFloat { top + (edges.last ?? 0) }
    }

    /// A view over the page, and what it was told to show.
    private struct Over {
        let view: NSHostingView<AnyView>
        let content: RowOverPage.Content
        let gutter: Gutter
        let width: CGFloat
    }

    let pane: ReadingPane
    private let session: ReadingSession
    private var reader: Reader { session.reader }

    var takeKeyboard: () -> Void = {}
    var highlighter: (any SyntaxHighlighter)?
    var environment = EnvironmentValues()

    private(set) var sight: Sight?
    private(set) var type: CodeType?
    private(set) var colors: Colors?
    private(set) var parts: [Part] = []
    private(set) var coloring: [String: (file: ChangedFile, highlights: SyntaxHighlights, words: WordChanges)] = [:]
    var icons: [String: NSImage] = [:]

    private let ruler = DiffRuler()
    private var heights = DiffHeights()
    /// How tall the comments and threads that were in view are.
    private var measured: [DiffPlace: CGFloat] = [:]
    private var beingColored: [String: Task<Void, Never>] = [:]
    private var following: [any NSObjectProtocol] = []

    private static let stripHeight: CGFloat = 200
    /// By their place on the page, counted from the top.
    private var strips: [Int: PaintedView] = [:]
    private var spareStrips: [PaintedView] = []
    /// Painted ones, for while it scrolls. Making the real ones takes several frames.
    private var paintedHeaders: [String: PaintedView] = [:]
    private var sparePaintedHeaders: [PaintedView] = []
    private var headers: [String: Over] = [:]
    /// Comments, threads, and gaps once nothing moves.
    private var overRows: [DiffPlace: Over] = [:]
    private let cursorLine = CursorLineView()
    /// What slides while a file folds.
    private var pictures: [PaintedView] = []
    /// What VoiceOver reads, for the lines around those in view.
    private var spokenLines: [SpokenLine.Place: SpokenLine] = [:]
    private var resting: Task<Void, Never>?

    private var jump: ReadingPane.Jump?
    /// Whether the pane still has to go there: at first it may have no size.
    private var isJumpDue = false
    /// While rows find their place, scrolling is part of that.
    private var isArranging = false
    /// Scrolling that nobody did by hand says nothing about what is being read.
    private var isScrolledByHand = true
    private var lastTop: CGFloat = 0
    private var dragStart = CGPoint.zero

    var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    override var isFlipped: Bool { true }

    init(of pane: ReadingPane, in session: ReadingSession) {
        self.pane = pane
        self.session = session
        super.init(frame: .zero)
        addSubview(cursorLine)
        addSubview(SlimScrollBar.Finder())
        pane.cursorOnScreen = { [weak self] in self?.cursorOnScreen($0) ?? $0 }
        pane.scrollHalfScreens = { [weak self] in self?.scrollHalfScreens($0) }
        pane.topOnScreen = { [weak self] in self?.topOnScreen() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// The pane shows something else from now on.
    func leave() {
        resting?.cancel()
        beingColored.values.forEach { $0.cancel() }
        pane.cursorOnScreen = { $0 }
        pane.scrollHalfScreens = { _ in }
        pane.topOnScreen = { nil }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        // Everything is on other pixels now.
        guard let sight else { return }
        self.sight = nil
        show(sight)
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        following.forEach(NotificationCenter.default.removeObserver)
        guard let clip = superview as? NSClipView else { return following = [] }
        following = [
            NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.scrolled() }
            },
            // There may be lines to show before there is any room for them, and it may grow.
            NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: clip, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.fit()
                    self?.goWhereAsked()
                    self?.scrolled()
                }
            },
        ]
    }

    // MARK: What is on it

    /// - Parameter animation: For a fold that someone clicked. Everything else is there at once.
    func show(_ new: Sight, animation: Animation? = nil) {
        let old = sight
        let slide = animation == nil ? nil : old.flatMap { startOfSlide(from: $0, to: new) }
        sight = new
        let isSetAnew = old.map {
            $0.paper != new.paper || $0.page.style != new.page.style || $0.page.width != new.page.width || $0.page.isNarrow != new.page.isNarrow
        } ?? true
        if isSetAnew {
            measured = [:]
            type = CodeType(font: new.paper.font, tabWidth: new.paper.tabWidth, palette: new.paper.palette, scale: scale)
            colors = Colors(new.paper.palette)
        }
        if isSetAnew || old?.matches != new.matches { strips.values.forEach { $0.needsDisplay = true } }

        // When nothing at all is different, it is something in the environment.
        if old == new || old?.hasSameRows(as: new) != true {
            arrange(refreshing: old == new || isSetAnew ? .everything : .whatChanged)
            withAnimation(animation) { refreshHeaders(isSetAnew || old == new) }
        }
        if let slide { finish(slide) }
        repaintMarks(from: old?.marks ?? [:])
        placeCursor()
        rest(after: .zero)
    }

    private enum Refresh { case nothing, whatChanged, everything }

    /// Puts every row in its place. What is being read stays where it is, unless there is somewhere
    /// to go. Comments say how tall they are only once they are there, so it may take a few turns.
    private func arrange(refreshing: Refresh = .nothing, to top: (() -> CGFloat?)? = nil) {
        guard sight != nil else { return }
        let (before, anchor) = (parts, anchor)
        isArranging = true
        var turn = 0
        var isSettled = false
        while !isSettled, turn < 5 {
            measure()
            fit()
            if let y = top.map({ $0() }) ?? anchor.flatMap(y) { move(to: y) }
            isSettled = !placeRows(refreshing: turn == 0 ? refreshing : .nothing)
            turn += 1
        }
        if !isSettled {
            measure()
            fit()
            placeRows()
        }
        isArranging = false

        let changed = firstChange(since: before)
        for strip in strips.values where strip.frame.maxY > changed { strip.needsDisplay = true }
        placeStrips()
        placeHeaders()
        placeCursor()
    }

    private func measure() {
        guard let sight else { return }
        var page = sight.page
        page.measured = measured
        heights = ruler.heights(of: page, font: sight.paper.font, scale: scale)

        let known = Dictionary(parts.map { ($0.file.path, $0) }) { first, _ in first }
        let comments = Dictionary(grouping: page.comments, by: \.subject.path)
        let discussions = Dictionary(grouping: page.discussions, by: \.path)
        let isSplit = page.style.isSplit

        parts = zip(page.files, heights.files).map { file, place in
            let isFolded = page.folded.contains(file.path)
            let (notes, talk) = (comments[file.path] ?? [], discussions[file.path] ?? [])
            let draft = page.draft?.subject.path == file.path ? page.draft : nil
            let before = known[file.path].flatMap { part in
                isSplit == wasSplit && !part.isFolded && part.file == file && part.comments == notes && part.draft == draft
                    && part.discussions == talk ? part.rows : nil
            }
            return Part(
                file: file, comments: notes, draft: draft, discussions: talk, top: place.top, edges: place.heights.edges,
                rows: isFolded ? [] : before ?? file.rows(comments: notes, draft: draft, discussions: talk, isSplit: isSplit),
                gutter: Gutter(for: file, style: page.style, isNarrow: page.isNarrow), isFolded: isFolded
            )
        }
        wasSplit = isSplit
    }

    private var wasSplit = false

    /// Where the page stops being as it was.
    private func firstChange(since before: [Part]) -> CGFloat {
        for (index, part) in parts.enumerated() {
            guard
                before.indices.contains(index), before[index].file == part.file, before[index].top == part.top,
                before[index].isFolded == part.isFolded
            else { return min(part.top, before.indices.contains(index) ? before[index].top : part.top) }
            guard before[index].edges != part.edges else { continue }
            let edge = zip(before[index].edges, part.edges).enumerated().first { $1.0 != $1.1 }?.offset ?? 0
            return part.top + part.edges[max(0, min(edge, part.edges.count) - 1)]
        }
        return parts.last?.bottom ?? 0
    }

    /// As tall as all of it, and never less than the pane.
    private func fit() {
        guard let sight else { return }
        let size = CGSize(width: sight.page.width, height: max(heights.total, superview?.bounds.height ?? 0))
        if size != frame.size { setFrameSize(size) }
        if visible.minY > bounds.height - visible.height { move(to: visible.minY) }
    }

    private func scrolled() {
        guard !isArranging, sight != nil else { return }
        if placeRows() { arrange() } else {
            placeStrips()
            placeHeaders()
        }
        // A file that only flies by isn't being read.
        if abs(visible.minY - lastTop) < 100 {
            if isScrolledByHand { readOn() }
            partsAround.forEach(color)
        }
        lastTop = visible.minY
        rest(after: .milliseconds(80))
    }

    /// The sidebar shows which file is being read.
    private func readOn() {
        if let path = topLine?.part.file.path, pane.path != path { pane.path = path }
    }

    /// Once nothing moves, whoever is looking may want to click, and there is time to get ready for
    /// what comes next.
    private func rest(after pause: Duration) {
        // Real headers would lie over what slides.
        let pause = pictures.isEmpty ? pause : max(pause, .milliseconds(200))
        resting?.cancel()
        resting = Task {
            guard (try? await Task.sleep(for: pause)) != nil else { return }
            placeRealHeaders()
            partsAround.forEach(color)
            if isScrolledByHand { readOn() }
            for (part, _) in headersInView where !part.isFolded { session.fill(part.file.path) }

            // One with each frame, so that scrolling can go on in between.
            for place in rows(in: visible).filter(\.row.isGap).map(\.place) + comingNotes {
                guard (try? await Task.sleep(for: .milliseconds(8))) != nil else { return }
                if let row = row(at: place), overRows[place] == nil, put(row) { arrange() }
            }
            for file in parts.map(\.file) where !hasIcon(of: file.path) {
                icon(of: file.path)
                guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return }
            }
        }
    }

    /// Those a few screens away, the closest first.
    private var comingNotes: [DiffPlace] {
        rows(in: visible.insetBy(dx: 0, dy: -visible.height * 2)).filter(\.row.isNote)
            .sorted { abs($0.frame.midY - visible.midY) < abs($1.frame.midY - visible.midY) }
            .prefix(20).map(\.place)
    }

    // MARK: Where things are

    private struct PlacedRow {
        let part: Part
        let row: DiffRow
        let frame: CGRect

        var place: DiffPlace { DiffPlace(path: part.file.path, row: row.id) }
    }

    private var visible: CGRect { superview?.bounds ?? .zero }

    /// What can be read: below the header that sticks to the top.
    private var readable: CGRect { visible.divided(atDistance: WindowLayout.headerHeight, from: .minYEdge).remainder }

    /// What the bar at the bottom covers.
    private var bottomInset: CGFloat { (sight?.page.bottom ?? 0) - DiffRuler.bottomMargin }

    /// The first part that ends below a height.
    func firstPart(below y: CGFloat) -> Int {
        parts.partitionPoint { $0.bottom > y }
    }

    private func part(at path: String) -> Part? { parts.first { $0.file.path == path } }

    private func rows(in rect: CGRect) -> [PlacedRow] {
        var rows: [PlacedRow] = []
        for part in parts[firstPart(below: rect.minY)...] {
            guard part.top < rect.maxY else { break }
            for index in max(0, part.edges.partitionPoint { $0 > rect.minY - part.top } - 1)..<part.rows.count {
                let row = placed(index, in: part)
                guard row.frame.minY < rect.maxY else { break }
                rows.append(row)
            }
        }
        return rows
    }

    private func placed(_ index: Int, in part: Part) -> PlacedRow {
        PlacedRow(part: part, row: part.rows[index], frame: CGRect(
            x: 0, y: part.top + part.edges[index], width: bounds.width, height: part.edges[index + 1] - part.edges[index]
        ))
    }

    private func row(at place: DiffPlace) -> PlacedRow? {
        guard let part = part(at: place.path), let index = part.rows.firstIndex(where: { $0.id == place.row }) else { return nil }
        return placed(index, in: part)
    }

    /// Where a line is, whichever row it is in.
    private func span(of position: LinePosition, in path: String) -> ClosedRange<CGFloat>? {
        guard let part = part(at: path), !part.isFolded else { return nil }
        return heights.span(of: DiffPlace(path: path, row: part.file.row(of: position, isSplit: wasSplit)))
    }

    /// The first line in view.
    private var topLine: PlacedRow? { rows(in: readable).first { $0.row.isCode && $0.frame.maxY > readable.minY } }

    /// The lines in view, to find the one under a point.
    private var linesInView: LineMap {
        var frames: [LineMap.Place: CGRect] = [:]
        for row in rows(in: visible) {
            let path = row.part.file.path
            switch row.row {
            case .line(let line): frames[.init(path: path, position: line.id)] = row.frame
            case .pair(let pair):
                // An unchanged line is the same one on both sides.
                if let line = pair.new, line.kind == .unchanged { frames[.init(path: path, position: line.id)] = row.frame; continue }
                let halves = row.frame.divided(atDistance: row.frame.width / 2, from: .minXEdge)
                if let old = pair.old { frames[.init(path: path, position: old.id)] = halves.slice }
                if let new = pair.new { frames[.init(path: path, position: new.id)] = halves.remainder }
            case .gap, .comment, .draft, .discussion: continue
            }
        }
        let lines = LineMap()
        lines.show(frames)
        return lines
    }

    private func cursorOnScreen(_ cursor: DiffCursor?) -> DiffCursor? {
        // A folded file has no line to look for.
        if let cursor {
            guard let position = cursor.position else { return cursor }
            if let span = span(of: position, in: cursor.path), span.upperBound > readable.minY, span.lowerBound < readable.maxY { return cursor }
        }
        return linesInView.place(under: readable.minY).map { DiffCursor(path: $0.path, position: $0.position) } ?? cursor
    }

    /// What to come back to when another tab shows here for a while.
    private func topOnScreen() -> ReadingPane.Sight? {
        let lines = linesInView
        guard let place = lines.place(under: readable.minY), let frame = lines.frame(of: place) else { return nil }
        let share = (frame.minY - visible.minY) / max(1, visible.height - frame.height)
        return .init(cursor: DiffCursor(path: place.path, position: place.position), share: share)
    }

    // MARK: Scrolling

    /// What stays in its place on screen while things above it change.
    private struct Anchor {
        let path: String
        let position: LinePosition?
        /// How far below the top of the pane it is.
        let distance: CGFloat
    }

    /// Nothing at the very top, where what comes in above has to show.
    private var anchor: Anchor? {
        guard visible.minY > 0 else { return nil }
        let first = firstPart(below: visible.minY)
        // A folded file at the top stays there when it unfolds.
        let isFolded = parts.indices.contains(first) && parts[first].isFolded
        if !isFolded, let top = topLine, case .line(let position) = top.row.id {
            return Anchor(path: top.part.file.path, position: position, distance: top.frame.minY - visible.minY)
        }
        return parts.indices.contains(first)
            ? Anchor(path: parts[first].file.path, position: nil, distance: parts[first].top - visible.minY) : nil
    }

    private func y(of anchor: Anchor) -> CGFloat? {
        guard let part = part(at: anchor.path) else { return nil }
        // All that is left of a folded file is its header, which was at the top.
        guard let position = anchor.position else { return part.top - anchor.distance }
        if part.isFolded { return part.top }
        guard let span = span(of: position, in: anchor.path) else { return nil }
        // It may be less tall now than what was out of view of it.
        return span.lowerBound - max(anchor.distance, WindowLayout.headerHeight + 1 - (span.upperBound - span.lowerBound))
    }

    private func move(to y: CGFloat) {
        guard let clip = superview as? NSClipView else { return }
        // On a whole pixel, or every line is a little blurred.
        let y = (min(max(y, 0), max(0, bounds.height - clip.bounds.height)) * scale).rounded() / scale
        guard y != clip.bounds.minY else { return }
        clip.scroll(to: CGPoint(x: 0, y: y))
        clip.enclosingScrollView?.reflectScrolledClipView(clip)
    }

    /// Scrolls without a hand, to a place that may move as comments near it turn out taller.
    private func go(to y: @escaping () -> CGFloat?) {
        isScrolledByHand = false
        isArranging = true
        if let y = y() { move(to: y) }
        let isChanged = placeRows()
        isArranging = false
        if isChanged { arrange(to: y) } else {
            placeStrips()
            placeHeaders()
        }
        lastTop = visible.minY
        rest(after: .milliseconds(80))
    }

    override func scrollWheel(with event: NSEvent) {
        isScrolledByHand = true
        super.scrollWheel(with: event)
    }

    func follow(_ jump: ReadingPane.Jump?) {
        guard jump != self.jump, jump != nil else { return }
        self.jump = jump
        isJumpDue = true
        goWhereAsked()
    }

    /// Nothing slides: a jump comes from a key or a click on a name, many times a minute.
    private func goWhereAsked() {
        guard isJumpDue, let jump, sight != nil, visible.height > 0 else { return }
        isJumpDue = false
        go { self.y(for: jump) }
    }

    /// Where to scroll to for a jump. Nil when there is no need to.
    private func y(for jump: ReadingPane.Jump) -> CGFloat? {
        guard let part = part(at: jump.cursor.path) else { return nil }
        let line = jump.cursor.position.flatMap { span(of: $0, in: jump.cursor.path) }
        let span = line ?? part.top...(part.top + WindowLayout.headerHeight)

        /// Puts a point of the line at the same point of the pane.
        func y(at share: CGFloat) -> CGFloat {
            span.lowerBound + share * (span.upperBound - span.lowerBound) - share * visible.height
        }
        switch jump.placement {
        case .top: return part.top
        case .middle: return y(at: 0.5)
        case .back(let share): return y(at: share)
        case .anywhere:
            // A header needs no room around it.
            if line == nil, span.lowerBound >= visible.minY, span.upperBound <= visible.maxY - bottomInset { return nil }
            guard line != nil, span.upperBound > visible.minY, span.lowerBound < visible.maxY else { return y(at: 0.5) }
            // Just enough, with a few lines beyond the cursor.
            let room = min((sight?.page.style.size ?? 0) * 1.6 * 4, readable.height / 4)
            if span.lowerBound - room < readable.minY { return y(at: (WindowLayout.headerHeight + room) / visible.height) }
            // What is being written under the line has to be in view as well.
            let draft = heights.span(of: DiffPlace(path: jump.cursor.path, row: .draft)).flatMap { $0.lowerBound == span.upperBound ? $0 : nil }
            if let draft, draft.upperBound > visible.maxY - bottomInset { return showing(draft) }
            return span.upperBound + room > readable.maxY - bottomInset ? y(at: (visible.height - bottomInset - room) / visible.height) : nil
        }
    }

    /// Just far enough to see the end of something, but never past its start.
    private func showing(_ span: ClosedRange<CGFloat>) -> CGFloat {
        min(span.upperBound - visible.height + bottomInset + 8, span.lowerBound - WindowLayout.headerHeight)
    }

    /// Counts in points and not in lines, so nothing is skipped where lines wrap or a comment
    /// is long. The cursor keeps its height on screen, and goes on to the end when scrolling can't.
    private func scrollHalfScreens(_ count: Int) {
        guard let sight else { return }
        let clear = readable.divided(atDistance: bottomInset, from: .maxYEdge).remainder
        let line = cursorOnScreen(pane.cursor).flatMap { cursor in cursor.position.flatMap { span(of: $0, in: cursor.path) } }
        let distance = CGFloat(count) * clear.height / 2
        let top = min(max(visible.minY + distance, 0), max(0, bounds.height - visible.height))

        // Not at the very edge, where all there is to see of a line may be a sliver.
        let edge = min(sight.page.style.size, clear.height / 2)
        let middle = line.map { ($0.lowerBound + $0.upperBound) / 2 } ?? clear.minY
        let goal = min(max(middle, clear.minY + edge), clear.maxY - edge) + distance - top
        if abs(top - visible.minY) >= 1 {
            go { top }
        }

        let side = pane.cursor?.side ?? .new
        let x = sight.page.style.isSplit ? visible.width * (side == .old ? 0.25 : 0.75) : nil
        // Without a line there are only folded files, a header each.
        guard let place = linesInView.place(at: goal + visible.minY, x: x) else {
            return reader.move(.lines(goal < visible.height / 2 ? -5 : 5))
        }
        reader.place(DiffCursor(path: place.path, position: place.position, side: side), in: pane)
        session.followCursor()
    }

    // MARK: Strips

    private func placeStrips() {
        guard sight != nil, visible.height > 0 else { return }
        let height = Self.stripHeight
        // One more on each side is ready before it comes into view.
        let first = max(0, Int((visible.minY / height).rounded(.down)) - 1)
        let last = max(first, min(Int(visible.maxY / height) + 1, Int(bounds.height / height)))

        for place in Array(strips.keys) where !(first...last).contains(place) {
            if let strip = strips.removeValue(forKey: place) { spareStrips.append(strip) }
        }
        for place in first...last {
            let frame = CGRect(x: 0, y: CGFloat(place) * height, width: bounds.width, height: height)
            if let strip = strips[place] {
                if strip.frame != frame { strip.frame = frame }
                continue
            }
            let strip = spareStrips.popLast() ?? add(below: true)
            strip.frame = frame
            strip.paint = { [weak self] context in
                guard let self else { return }
                context.translateBy(x: 0, y: -frame.minY)
                // As wide as the page is by then. Whatever isn't cleared shows what was painted there before.
                paint(CGRect(x: 0, y: frame.minY, width: bounds.width, height: height), in: context)
            }
            strip.needsDisplay = true
            strips[place] = strip
        }
    }

    private func add(below: Bool) -> PaintedView {
        let view = PaintedView()
        addSubview(view, positioned: below ? .below : .above, relativeTo: below ? subviews.first : nil)
        return view
    }

    /// Only where a mark came or went: while lines are being marked, this is done for each one.
    private func repaintMarks(from old: [String: LineMarks]) {
        guard let new = sight?.marks, new != old else { return }
        let changed = Set(old.keys).union(new.keys).filter { old[$0] ?? .none != new[$0] ?? .none }

        for strip in strips.values where !strip.needsDisplay {
            strip.needsDisplay = rows(in: strip.frame).contains { row in
                let path = row.part.file.path
                guard changed.contains(path) else { return false }
                let (before, after) = (old[path] ?? .none, new[path] ?? .none)
                return switch row.row {
                case .line(let line): before[line] != after[line]
                case .pair(let pair): [pair.old, pair.new].compactMap(\.self).contains { before[$0] != after[$0] }
                case .gap, .comment, .draft, .discussion: false
                }
            }
        }
    }

    private func placeCursor() {
        let span = sight?.cursor.flatMap { cursor in cursor.position.flatMap { self.span(of: $0, in: cursor.path) } }
        cursorLine.isHidden = span == nil
        guard let span, let sight else { return }
        cursorLine.frame = CGRect(x: 0, y: span.lowerBound, width: bounds.width, height: span.upperBound - span.lowerBound)
        cursorLine.show(sight.paper.palette.text, isActive: sight.isActive)
    }

    // MARK: Over the page

    /// Puts the comments and threads in view where they go, and takes away what is far from it.
    ///
    /// - Returns: Whether one turned out taller or shorter than thought.
    @discardableResult
    private func placeRows(refreshing: Refresh = .nothing) -> Bool {
        let reach = visible.insetBy(dx: 0, dy: -max(Self.stripHeight, visible.height * 4))
        for (place, over) in overRows {
            let span = heights.span(of: place)
            let isNear = span.map { $0.upperBound > reach.minY && $0.lowerBound < reach.maxY } ?? false
            // The one that is being written has the keyboard, wherever it is.
            if span == nil || !isNear && place.row != .draft {
                over.view.removeFromSuperview()
                overRows[place] = nil
            }
        }
        var isChanged = false
        for row in rows(in: visible.insetBy(dx: 0, dy: -Self.stripHeight)) where row.row.isNote {
            if put(row, refreshing: refreshing) { isChanged = true }
        }
        for place in overRows.keys {
            if refreshing != .nothing, let row = row(at: place), put(row, refreshing: refreshing) { isChanged = true }
            guard let view = overRows[place]?.view, let span = heights.span(of: place) else { continue }
            let frame = CGRect(x: 0, y: span.lowerBound, width: bounds.width, height: span.upperBound - span.lowerBound)
            if view.frame != frame { view.frame = frame }
        }
        return isChanged
    }

    /// - Returns: Whether it is taller or shorter than thought.
    private func put(_ row: PlacedRow, refreshing: Refresh = .nothing) -> Bool {
        guard let sight else { return false }
        let place = row.place
        let number: Int = if case .comment(let comment) = row.row { sight.numbers[comment.id] ?? 0 } else { 0 }
        let outcome: String? = if case .discussion(let discussion) = row.row { sight.outcomes[discussion.id] } else { nil }
        let content = RowOverPage.Content.row(row.row, number: number, outcome: outcome)

        let over = overRows[place]
        let isSame = over.map { $0.content == content && $0.gutter == row.part.gutter && $0.width == bounds.width } ?? false
        guard !isSame || refreshing == .everything else { return false }

        let root = root(content, path: place.path, gutter: row.part.gutter) { [weak self] in self?.grew($0, at: place) }
        let view = over?.view ?? NSHostingView(rootView: root)
        overRows[place] = Over(view: view, content: content, gutter: row.part.gutter, width: bounds.width)
        if over == nil {
            view.safeAreaRegions = []
            view.frame = row.frame
            addSubview(view, positioned: .above, relativeTo: cursorLine)
        } else {
            view.rootView = root
        }
        guard row.row.isNote else { return false }
        return take(view.fittingSize.height, at: place)
    }

    private func root(
        _ content: RowOverPage.Content, path: String, gutter: Gutter = .none, grow: @escaping (CGFloat) -> Void = { _ in }
    ) -> AnyView {
        AnyView(
            RowOverPage(content: content, path: path, pane: pane, gutter: gutter, width: bounds.width, session: session, grow: grow)
                .environment(\.self, environment)
        )
    }

    /// Keeps how tall a comment is.
    private func take(_ height: CGFloat, at place: DiffPlace) -> Bool {
        let height = (height * scale).rounded() / scale
        guard height > 0, measured[place] != height else { return false }
        measured[place] = height
        return true
    }

    /// Something was typed, unfolded, or came in.
    private func grew(_ height: CGFloat, at place: DiffPlace) {
        guard !isArranging, overRows[place] != nil, take(height, at: place) else { return }
        arrange()
        guard place.row == .draft, let span = heights.span(of: place), span.upperBound > visible.maxY - bottomInset else { return }
        go { self.showing(span) }
    }

    // MARK: Headers

    /// Every file in view has one. That of the first sticks to the top until its file ends.
    private var headersInView: [(part: Part, frame: CGRect)] {
        guard sight != nil else { return [] }
        let height = WindowLayout.headerHeight
        return parts[firstPart(below: visible.minY)...].prefix { $0.top < visible.maxY }.map { part in
            let y = max(part.top, min(max(visible.minY, 0), part.bottom - height))
            return (part, CGRect(x: 0, y: y, width: bounds.width, height: height))
        }
    }

    private func placeHeaders() {
        let inView = headersInView
        let paths = Set(inView.map(\.part.file.path))
        for path in Array(headers.keys) where !paths.contains(path) { headers.removeValue(forKey: path)?.view.removeFromSuperview() }
        for path in Array(paintedHeaders.keys) where !paths.contains(path) {
            guard let view = paintedHeaders.removeValue(forKey: path) else { continue }
            view.isHidden = true
            sparePaintedHeaders.append(view)
        }
        for (part, frame) in inView {
            let path = part.file.path
            if let view = headers[path]?.view, view.frame != frame { view.frame = frame }
            if let view = paintedHeaders[path] {
                if view.frame != frame { view.frame = frame }
                continue
            }
            let view = sparePaintedHeaders.popLast() ?? add(below: false)
            view.isHidden = false
            view.frame = frame
            view.paint = { [weak self] context in
                guard let self, let part = self.part(at: path) else { return }
                paint(part, in: CGRect(x: 0, y: 0, width: bounds.width, height: WindowLayout.headerHeight), context)
            }
            view.needsDisplay = true
            paintedHeaders[path] = view
        }
    }

    private func refreshHeaders(_ isEverythingNew: Bool) {
        paintedHeaders.values.forEach { $0.needsDisplay = true }
        for (path, over) in headers {
            guard let part = part(at: path) else { continue }
            let content = content(ofHeader: part)
            guard isEverythingNew || over.content != content || over.width != bounds.width else { continue }
            over.view.rootView = root(content, path: path)
            headers[path] = Over(view: over.view, content: content, gutter: .none, width: bounds.width)
        }
    }

    private func content(ofHeader part: Part) -> RowOverPage.Content {
        .header(part.file, isFolded: part.isFolded, isViewed: sight?.viewed.contains(part.file.path) == true)
    }

    private func placeRealHeaders() {
        for (part, frame) in headersInView where headers[part.file.path] == nil {
            let content = content(ofHeader: part)
            let view = NSHostingView(rootView: root(content, path: part.file.path))
            view.sizingOptions = []
            view.safeAreaRegions = []
            view.frame = frame
            addSubview(view, positioned: .above, relativeTo: nil)
            headers[part.file.path] = Over(view: view, content: content, gutter: .none, width: bounds.width)
        }
    }

    // MARK: Folding

    /// One file folds or unfolds, and what is under it slides along.
    private struct Slide {
        let path: String
        let isFolding: Bool
        /// Everything under the header, as it was.
        let before: PaintedView
        /// Where the file ended.
        let end: CGFloat
    }

    private static let slideDuration = 0.16

    private func startOfSlide(from old: Sight, to new: Sight) -> Slide? {
        pictures.forEach { $0.removeFromSuperview() }
        pictures = []
        let changed = old.page.folded.symmetricDifference(new.page.folded)
        guard
            changed.count == 1, let path = changed.first, old.page.files == new.page.files, old.page.width == new.page.width,
            let header = headersInView.first(where: { $0.part.file.path == path }), header.frame.maxY < visible.maxY
        else { return nil }
        return Slide(
            path: path, isFolding: new.page.folded.contains(path),
            before: picture(from: header.frame.maxY), end: header.part.bottom - header.frame.maxY
        )
    }

    private func finish(_ slide: Slide) {
        guard let header = headersInView.first(where: { $0.part.file.path == slide.path }) else {
            return slide.before.removeFromSuperview()
        }
        let top = header.frame.maxY
        // The page may have moved under it.
        slide.before.setFrameOrigin(CGPoint(x: 0, y: top))
        let distance = min(slide.isFolding ? slide.end : header.part.bottom - top, visible.height)
        let moving: PaintedView
        if slide.isFolding {
            moving = picture(from: top)
            pictures = [slide.before, moving]
        } else {
            moving = slide.before
            pictures = [moving]
        }
        let animation = CASpringAnimation(perceptualDuration: Self.slideDuration, bounce: 0)
        animation.keyPath = "transform.translation.y"
        (animation.fromValue, animation.toValue) = slide.isFolding ? (distance, 0) : (0, distance)
        animation.duration = Self.slideDuration
        animation.fillMode = .both
        animation.isRemovedOnCompletion = false
        moving.layer?.add(animation, forKey: "slide")

        // The header stays on top of what slides out from under it.
        if let view = headers[slide.path]?.view ?? paintedHeaders[slide.path] {
            addSubview(view, positioned: .above, relativeTo: nil)
        }
        Task { [weak self, pictures] in
            try? await Task.sleep(for: .seconds(Self.slideDuration))
            pictures.forEach { $0.removeFromSuperview() }
            self?.pictures.removeAll { pictures.contains($0) }
        }
    }

    /// What is in view under a height, with its headers and comments, over everything else.
    private func picture(from top: CGFloat) -> PaintedView {
        let rect = CGRect(x: 0, y: top, width: bounds.width, height: visible.maxY - top)
        let notes = overRows.values.map(\.view).filter { $0.frame.intersects(rect) }
        let view = add(below: false)
        view.frame = rect
        view.paint = { [weak self] context in
            guard let self else { return }
            context.translateBy(x: 0, y: -top)
            paint(rect, in: context)
            for note in notes {
                guard let copy = note.bitmapImageRepForCachingDisplay(in: note.bounds) else { continue }
                note.cacheDisplay(in: note.bounds, to: copy)
                copy.draw(in: note.frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
            for (part, _) in headersInView where part.top >= top {
                context.saveGState()
                context.translateBy(x: 0, y: part.top)
                paint(part, in: CGRect(x: 0, y: 0, width: rect.width, height: WindowLayout.headerHeight), context)
                context.restoreGState()
            }
        }
        view.paintNow()
        return view
    }

    // MARK: Colours

    /// Lines are plain until their file has been read.
    func color(_ part: Part) {
        let path = part.file.path
        guard coloring[path]?.file != part.file, beingColored[path] == nil, let highlighter else { return }
        beingColored[path] = Task { [weak self, file = part.file] in
            // Files that only fly by stay plain.
            try? await Task.sleep(for: .milliseconds(60))
            guard self?.partsAround.contains(where: { $0.file.path == path }) == true else {
                self?.beingColored[path] = nil
                return
            }
            let words = await Self.words(in: file)
            let highlights = await highlighter.highlight(file)
            guard let self else { return }
            beingColored[path] = nil
            coloring[path] = (file, highlights, words)
            await repaintColors(of: path)
        }
    }

    /// The files in view, and those that will be soon, to have their colours by then.
    private var partsAround: ArraySlice<Part> {
        let first = firstPart(below: visible.minY - 1000)
        return parts[first...].prefix { $0.top < visible.maxY + 1000 }
    }

    /// One strip with each frame, from the middle of the pane. All at once would take several.
    private func repaintColors(of path: String) async {
        guard let part = part(at: path) else { return }
        let places = strips.filter { $1.frame.maxY > part.top && $1.frame.minY < part.bottom }
            .sorted { abs($0.value.frame.midY - visible.midY) < abs($1.value.frame.midY - visible.midY) }.map(\.key)
        for place in places {
            strips[place]?.needsDisplay = true
            try? await Task.sleep(for: .milliseconds(8))
        }
    }

    @concurrent
    private static func words(in file: ChangedFile) async -> WordChanges { WordChanges(in: file) }

    // MARK: Writing

    /// SwiftUI only tells the view that fills the window of keys with Command, so the composer in
    /// here never hears of the one that saves.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let isReturn = event.charactersIgnoringModifiers == "\r" && event.modifierFlags.contains(.command)
        if isReturn, let draft = session.markup.draft, draft.isWritten, isInComposer(window?.firstResponder) {
            session.markup.save(to: session.desk)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private func isInComposer(_ responder: NSResponder?) -> Bool {
        guard let view = responder as? NSView else { return false }
        return overRows.contains { $0.key.row == .draft && view.isDescendant(of: $0.value.view) }
    }

    // MARK: VoiceOver

    override func isAccessibilityElement() -> Bool { false }

    /// The lines a screen around what is in view, and the views between them, from top to bottom.
    /// Going to one that is out of view scrolls there, and then there are more.
    override func accessibilityChildren() -> [Any]? {
        var lines: [SpokenLine.Place: SpokenLine] = [:]
        var children: [(top: CGFloat, left: CGFloat, element: Any)] = []

        for row in rows(in: visible.insetBy(dx: 0, dy: -visible.height)) {
            let halves = row.frame.divided(atDistance: row.frame.width / 2, from: .minXEdge)
            let parts: [(line: DiffLine?, frame: CGRect)] = switch row.row {
            case .line(let line): [(line, row.frame)]
            case .pair(let pair): [(pair.old, halves.slice), (pair.new, halves.remainder)]
            case .gap, .comment, .draft, .discussion: []
            }
            for (side, (line, frame)) in parts.enumerated() {
                guard let line else { continue }
                let place = SpokenLine.Place(path: row.part.file.path, position: line.id, side: side)
                // The same one each time, or VoiceOver loses its place.
                let element = spokenLines[place] ?? SpokenLine.on(self)
                element.setAccessibilityLabel(line.accessibilityLabel)
                element.place = frame
                lines[place] = element
                children.append((frame.minY, frame.minX, element))
            }
        }
        spokenLines = lines
        for view in overRows.values.map(\.view) + headers.values.map(\.view) {
            children.append((view.frame.minY, 0, view))
        }
        let sorted = children.sorted { ($0.top, $0.left) < ($1.top, $1.left) }.map(\.element)
        return NSAccessibility.unignoredChildren(from: sorted)
    }

    /// Scrolls to what VoiceOver goes to, if it isn't in view.
    func bring(_ frame: CGRect) {
        guard frame.minY < readable.minY || frame.maxY > readable.maxY - bottomInset else { return }
        go { [self] in frame.midY - visible.height / 2 }
        NSAccessibility.post(element: self, notification: .layoutChanged)
    }

    // MARK: Marking

    /// Reviews are read beside the agent, so the click that brings the window forward counts.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// What is only painted turns real for the click that lands on it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if [.leftMouseDown, .rightMouseDown].contains(NSApp.currentEvent?.type) {
            placeRealHeaders()
            let place = superview.map { convert(point, from: $0) } ?? point
            for row in rows(in: visible) where row.row.isGap && row.frame.contains(place) { _ = put(row) }
            // One that was just made finds nothing under the pointer until it is laid out.
            for view in overRows.values.map(\.view) + headers.values.map(\.view) where view.frame.contains(place) { view.layoutSubtreeIfNeeded() }
        }
        return super.hitTest(point)
    }

    /// A click marks one line; dragging, or clicking again with Shift, marks up to there.
    override func mouseDown(with event: NSEvent) {
        dragStart = convert(event.locationInWindow, from: nil)
        mark(to: dragStart, with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        mark(to: convert(event.locationInWindow, from: nil), with: event)
    }

    private func mark(to point: CGPoint, with event: NSEvent) {
        guard reader.carried == nil else { return }
        reader.focus(pane)
        // Not from the header, which carries the pane.
        guard !session.isWriting, dragStart.y > readable.minY else { return }
        takeKeyboard()
        reader.isMarking = false

        // A drag stays on the side of the diff it started on.
        let x = sight?.page.style.isSplit == true ? dragStart.x : nil
        let lines = linesInView
        guard let start = lines.place(at: dragStart.y, x: x) else { return }

        if !event.modifierFlags.contains(.shift) { session.markup.mark(start.position, in: start.path, extending: false) }
        if let end = lines.place(at: point.y, x: x, in: start.path) {
            session.markup.mark(end.position, in: start.path, extending: true)
            let side: Motion.Side = x.map { $0 < bounds.width / 2 ? .old : .new } ?? .new
            reader.place(DiffCursor(path: end.path, position: end.position, side: side), in: pane)
        }
    }
}

/// Shows where the keyboard is, like Vim's cursor line.
private final class CursorLineView: NSView {
    private let bar = CALayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(bar)
        layerContentsRedrawPolicy = .never
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ color: HexColor, isActive: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.backgroundColor = .of(color, opacity: isActive ? 0.08 : 0.03)
        bar.backgroundColor = .of(color, opacity: isActive ? 0.7 : 0.2)
        bar.frame = CGRect(x: 0, y: 0, width: 2, height: bounds.height)
        CATransaction.commit()
    }
}
