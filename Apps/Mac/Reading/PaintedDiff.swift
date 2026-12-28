import Appearance
import CoreText
import CoreVideo
import DesignSystem
import IOSurface
import PullRequests
import Reading
import Reviews
import SwiftUI

/// A prototype, to see how fast a diff can scroll. Its lines are painted on one page instead of
/// being a view each. It draws and scrolls, and that is all: no comments, marks, cursor or keys.
///
/// `revbud -paintsDiff YES` turns it on.
struct PaintedDiff: View {
    static let isOn = UserDefaults.standard.bool(forKey: "paintsDiff")

    let review: Review
    let pane: ReadingPane

    @Environment(Reader.self) private var reader
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.palette) private var palette
    @Environment(\.isPaneNarrow) private var isPaneNarrow
    @Environment(\.bottomInset) private var bottomInset
    @Environment(\.fontResolutionContext) private var fonts
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var width: CGFloat = 0

    var body: some View {
        let files = reader.files(in: pane)
        PaintedScroll(
            page: DiffRuler.Page(
                files: files, folded: Set(files.map(\.path).filter { reader.isFolded($0, in: pane) }),
                comments: [], draft: nil, discussions: [], toggledMessages: [],
                style: codeStyle, width: width, isNarrow: isPaneNarrow, bottom: bottomInset + DiffRuler.bottomMargin
            ),
            paper: Paper(
                palette: palette, font: codeStyle.font.resolve(in: fonts).ctFont,
                numberFont: codeStyle.font(scaledBy: 0.88).resolve(in: fonts).ctFont,
                contextFont: codeStyle.font(scaledBy: 0.86).resolve(in: fonts).ctFont, tabWidth: codeStyle.tabWidth
            ),
            matches: reader.matches, jump: pane.jump, highlighter: highlighter,
            header: { [pane] in PaintedFileHeader(file: $0, pane: pane) },
            isViewed: { [review] in review.hasViewed($0) },
            read: { [pane] path in if pane.path != path { pane.path = path } }
        )
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .background(.palette(\.background))
    }
}

/// The header is still a view. There are never more than a few, and they are used again.
private struct PaintedFileHeader: View {
    let file: ChangedFile
    let pane: ReadingPane

    @Environment(Reader.self) private var reader
    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        FileHeader(file: file, pane: pane, isFolded: reader.isFolded(file.path, in: pane), isViewed: desk.review?.hasViewed(file) == true)
    }
}

/// The colours and typefaces of a page.
private struct Paper: Equatable {
    let palette: Palette
    let font: CTFont
    let numberFont: CTFont
    let contextFont: CTFont
    let tabWidth: Int
}

private struct PaintedScroll: NSViewRepresentable {
    let page: DiffRuler.Page
    let paper: Paper
    let matches: SearchMatches?
    let jump: ReadingPane.Jump?
    let highlighter: any SyntaxHighlighter
    let header: (ChangedFile) -> PaintedFileHeader
    let isViewed: (ChangedFile) -> Bool
    let read: (String) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let view = NSScrollView()
        view.documentView = DiffPage()
        view.hasVerticalScroller = true
        view.scrollerStyle = .overlay
        view.verticalScroller?.controlSize = .small
        view.automaticallyAdjustsContentInsets = false
        view.drawsBackground = false
        view.contentView.postsBoundsChangedNotifications = true
        view.contentView.postsFrameChangedNotifications = true
        return view
    }

    func updateNSView(_ view: NSScrollView, context: Context) {
        guard let diff = view.documentView as? DiffPage, page.width > 0 else { return }
        let environment = context.environment
        diff.header = { [header] file in AnyView(header(file).environment(\.self, environment)) }
        diff.read = read
        diff.highlighter = highlighter
        diff.trailingInset = context.environment.headerTrailingInset
        diff.isViewed = isViewed
        diff.repaintHeaders()
        diff.show(page, on: paper, matches: matches)
        diff.follow(jump)
    }
}

/// All the lines, on one page as tall as the diff. A few strips cover what is in view. One that
/// scrolls away is painted again on the other side, so it takes as much memory for any diff.
private final class DiffPage: NSView {
    var header: (ChangedFile) -> AnyView = { _ in AnyView(EmptyView()) }
    var read: (String) -> Void = { _ in }
    var highlighter: (any SyntaxHighlighter)?
    var trailingInset: CGFloat = 0
    var isViewed: (ChangedFile) -> Bool = { _ in false }

    private struct Part {
        let file: ChangedFile
        let top: CGFloat
        let edges: [CGFloat]
        let rows: [DiffRow]
        let gutter: Gutter
        let isFolded: Bool

        var bottom: CGFloat { top + (edges.last ?? 0) }
    }

    private struct Colors {
        let background, text, secondary, added, removed, addedLine, removedLine, empty, divider, separator, gap, gapContext: CGColor

        init(_ palette: Palette) {
            background = .of(palette.background)
            text = .of(palette.text)
            secondary = .of(palette.secondaryText)
            added = .of(palette.added)
            removed = .of(palette.removed)
            addedLine = .of(palette.added, opacity: 0.12)
            removedLine = .of(palette.removed, opacity: 0.12)
            empty = .of(palette.text, opacity: 0.03)
            divider = .of(palette.text, opacity: 0.08)
            // That of a `Divider`.
            separator = CGColor(gray: palette.isDark ? 1 : 0, alpha: 0.1)
            gap = .of(palette.raised, opacity: 0.6)
            gapContext = .of(palette.secondaryText, opacity: 0.8)
        }
    }

    private let ruler = DiffRuler(isExact: true)
    private var page: DiffRuler.Page?
    private var paper: Paper?
    private var type: CodeType?
    private var colors: Colors?
    private var parts: [Part] = []
    private var total: CGFloat = 0
    private var matches: SearchMatches?
    private var coloring: [String: (file: ChangedFile, highlights: SyntaxHighlights, words: WordChanges)] = [:]
    private var beingColored: [String: Task<Void, Never>] = [:]
    private var headers: [String: NSHostingView<AnyView>] = [:]
    private var spareHeaders: [NSHostingView<AnyView>] = []
    private var jump: ReadingPane.Jump?
    private var following: [any NSObjectProtocol] = []

    private static let stripHeight: CGFloat = 200
    /// By their place on the page, counted from the top.
    private var strips: [Int: PaintedView] = [:]
    private var spareStrips: [PaintedView] = []
    /// Painted ones, for while it scrolls. Making the real ones takes several frames.
    private var paintedHeaders: [String: PaintedView] = [:]
    private var sparePaintedHeaders: [PaintedView] = []
    private var icons: [String: NSImage] = [:]
    private var resting: Task<Void, Never>?

    private var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    override var isFlipped: Bool { true }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        guard let paper else { return }
        // Everything is on other pixels now.
        guard let page else { return }
        self.page = nil
        show(page, on: paper, matches: matches)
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
                    self?.scrolled()
                }
            },
        ]
    }

    // MARK: What is on it

    func show(_ page: DiffRuler.Page, on paper: Paper, matches: SearchMatches?) {
        let isSame = page == self.page && paper == self.paper
        guard !isSame || matches != self.matches else { return }
        self.matches = matches
        for strip in strips.values { strip.needsDisplay = true }
        guard !isSame else { return }

        let known = Dictionary(parts.map { ($0.file.path, $0) }) { first, _ in first }
        let isSplitAsBefore = self.page?.style.isSplit == page.style.isSplit
        (self.page, self.paper) = (page, paper)
        type = CodeType(font: paper.font, tabWidth: paper.tabWidth, palette: paper.palette, scale: scale)
        colors = Colors(paper.palette)

        let heights = ruler.heights(of: page, font: paper.font, scale: scale)
        parts = zip(page.files, heights.files).map { file, place in
            let isFolded = page.folded.contains(file.path)
            let before = known[file.path].flatMap { isSplitAsBefore && !$0.isFolded && $0.file == file ? $0.rows : nil }
            return Part(
                file: file, top: place.top, edges: place.heights.edges,
                rows: isFolded ? [] : before ?? file.rows(isSplit: page.style.isSplit),
                gutter: Gutter(for: file, style: page.style, isNarrow: page.isNarrow), isFolded: isFolded
            )
        }
        total = heights.total
        fit()
        for path in Array(headers.keys) { putAway(path) }
        for header in paintedHeaders.values { header.needsDisplay = true }
        placeStrips()
        placeHeaders()
        rest(after: .zero)
    }

    /// As tall as all of it, and never less than the pane.
    private func fit() {
        guard let page else { return }
        let size = CGSize(width: page.width, height: max(total, superview?.bounds.height ?? 0))
        if size != frame.size { setFrameSize(size) }
    }

    private func scrolled() {
        placeStrips()
        placeHeaders()
        rest(after: .milliseconds(80))
    }

    /// Once nothing moves, whoever is looking may want to click, and the sidebar can follow.
    private func rest(after pause: Duration) {
        resting?.cancel()
        resting = Task {
            guard (try? await Task.sleep(for: pause)) != nil else { return }
            placeRealHeaders()
            colorWhatIsInView()
        }
    }

    // MARK: Strips

    private func placeStrips() {
        guard page != nil, let visible = superview?.bounds, visible.height > 0 else { return }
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
                context.translateBy(x: 0, y: -frame.minY)
                self?.paint(frame, in: context)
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

    func follow(_ jump: ReadingPane.Jump?) {
        guard jump != self.jump, let jump, let part = parts.first(where: { $0.file.path == jump.cursor.path }) else { return }
        self.jump = jump
        let row = jump.cursor.position.flatMap { position in part.rows.firstIndex { $0.id == .line(position) } }
        let y = row.map { part.top + part.edges[$0] - visibleRect.height / 2 } ?? part.top
        scroll(CGPoint(x: 0, y: y))
    }

    /// The first part that ends below a height.
    private func firstPart(below y: CGFloat) -> Int {
        var (low, high) = (0, parts.count)
        while low < high {
            let middle = (low + high) / 2
            if parts[middle].bottom > y { high = middle } else { low = middle + 1 }
        }
        return low
    }

    // MARK: Headers

    /// Every file in view has one. That of the first sticks to the top until its file ends.
    private var headersInView: [(part: Part, frame: CGRect)] {
        guard page != nil, let visible = superview?.bounds else { return [] }
        let height = WindowLayout.headerHeight
        return parts[firstPart(below: visible.minY)...].prefix { $0.top < visible.maxY }.map { part in
            let y = max(part.top, min(max(visible.minY, 0), part.bottom - height))
            return (part, CGRect(x: 0, y: y, width: bounds.width, height: height))
        }
    }

    private func placeHeaders() {
        let inView = headersInView
        let paths = Set(inView.map(\.part.file.path))
        for path in Array(headers.keys) where !paths.contains(path) { putAway(path) }
        for path in Array(paintedHeaders.keys) where !paths.contains(path) {
            guard let view = paintedHeaders.removeValue(forKey: path) else { continue }
            view.isHidden = true
            sparePaintedHeaders.append(view)
        }
        for (part, frame) in inView {
            if let view = headers[part.file.path], view.frame != frame { view.frame = frame }
            if let view = paintedHeaders[part.file.path] {
                if view.frame != frame { view.frame = frame }
                continue
            }
            let view = sparePaintedHeaders.popLast() ?? add(below: false)
            view.isHidden = false
            view.frame = frame
            view.paint = { [weak self] context in self?.paint(part, in: CGRect(origin: .zero, size: frame.size), context) }
            view.needsDisplay = true
            paintedHeaders[part.file.path] = view
        }
    }

    func repaintHeaders() {
        for header in paintedHeaders.values { header.needsDisplay = true }
    }

    private func placeRealHeaders() {
        let inView = headersInView
        for (part, frame) in inView where headers[part.file.path] == nil { takeOut(for: part.file).frame = frame }
        if let path = inView.first?.part.file.path { read(path) }
    }

    private func takeOut(for file: ChangedFile) -> NSHostingView<AnyView> {
        let view: NSHostingView<AnyView>
        if let spare = spareHeaders.popLast() {
            view = spare
            view.rootView = header(file)
            view.isHidden = false
        } else {
            view = NSHostingView(rootView: header(file))
            view.sizingOptions = []
            view.safeAreaRegions = []
            addSubview(view)
        }
        addSubview(view, positioned: .above, relativeTo: nil)
        headers[file.path] = view
        return view
    }

    private func putAway(_ path: String) {
        guard let view = headers.removeValue(forKey: path) else { return }
        view.isHidden = true
        spareHeaders.append(view)
    }

    // MARK: Colours

    /// Lines are plain until their file has been read.
    private func color(_ part: Part) {
        let path = part.file.path
        guard coloring[path]?.file != part.file, beingColored[path] == nil, let highlighter else { return }
        beingColored[path] = Task { [weak self, file = part.file] in
            // Files that only fly by stay plain.
            try? await Task.sleep(for: .milliseconds(60))
            guard self?.isInView(path) == true else {
                self?.beingColored[path] = nil
                return
            }
            let words = await Self.words(in: file)
            let highlights = await highlighter.highlight(file)
            guard let self else { return }
            beingColored[path] = nil
            coloring[path] = (file, highlights, words)
            if let part = parts.first(where: { $0.file.path == path }) {
                for strip in strips.values where strip.frame.maxY > part.top && strip.frame.minY < part.bottom { strip.needsDisplay = true }
            }
        }
    }

    private func isInView(_ path: String) -> Bool { paintedHeaders[path] != nil }

    /// For files that came to rest here, but were painted while they flew by.
    private func colorWhatIsInView() { headersInView.forEach { color($0.part) } }

    @concurrent
    private static func words(in file: ChangedFile) async -> WordChanges { WordChanges(in: file) }

    // MARK: Painting

    /// The same as `FileHeader`, but for what only a pointer needs.
    private func paint(_ part: Part, in frame: CGRect, _ context: CGContext) {
        guard let colors, let paper else { return }
        let file = part.file
        context.setFillColor(colors.background)
        context.fill(frame)
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)

        func draw(_ image: NSImage?, at x: CGFloat, width: CGFloat) -> CGFloat {
            guard let image else { return x + width }
            self.draw(image, around: CGPoint(x: x + width / 2, y: frame.midY))
            return x + width
        }
        let mono = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular) as CTFont
        /// Where a `Text` in the middle of the header has its baseline.
        func baseline(_ font: CTFont) -> CGFloat { self.baseline(of: font, around: frame.midY) }

        var x: CGFloat = 10
        if page?.folded != nil {
            // Turned like the real one, because the one that points down has another shape.
            context.saveGState()
            context.translateBy(x: x + 6, y: frame.midY)
            if !part.isFolded { context.rotate(by: .pi / 2) }
            if let chevron = symbol("chevron.right", size: 9, .bold, paper.palette.secondaryText) {
                let size = chevron.size
                chevron.draw(
                    in: CGRect(x: -size.width / 2 + 0.25, y: -size.height / 2 - 0.25, width: size.width, height: size.height),
                    from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
                )
            }
            context.restoreGState()
            x += 12 + 6
        }
        let icon = icon(of: file.path)
        x = draw(icon, at: x, width: icon?.size.width ?? 16) + 6

        let isViewed = isViewed(file)
        let ink = isViewed ? paper.palette.text : paper.palette.secondaryText
        let box = symbol(isViewed ? "checkmark.square.fill" : "square", size: 11.5, .regular, ink)
        let plain = NSFont.systemFont(ofSize: 11.5) as CTFont
        let words = CTLine.of("Viewed", plain, .of(ink))
        let boxWidth: CGFloat = 13
        let viewedStart = frame.maxX - max(10, trailingInset) - 7 - onPixels(words.width) - 5 - boxWidth
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: 0, width: max(0, viewedStart - 67), height: frame.height))
        if let folder = file.folder { x += write(folder + "/", mono, colors.secondary, at: x, baseline(mono), context) }
        x += write(file.name, mono, colors.text, at: x, baseline(mono), context) + 8
        context.restoreGState()

        let small = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular) as CTFont
        if file.additions > 0 { x += write("+\(file.additions)", small, colors.added, at: x, baseline(small), context) + 5 }
        if file.deletions > 0 { write("−\(file.deletions)", small, colors.removed, at: x, baseline(small), context) }

        words.draw(at: draw(box, at: viewedStart, width: boxWidth) + 5, baseline(plain), in: context)

        context.setFillColor(colors.separator)
        context.fill(CGRect(x: 0, y: frame.maxY - 1, width: frame.width, height: 1))
    }

    private func symbol(_ name: String, size: CGFloat, _ weight: NSFont.Weight, _ color: HexColor) -> NSImage? {
        let key = "\(name) \(color)"
        if let known = icons[key] { return known }
        let style = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
            .applying(.init(paletteColors: [NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)]))
        icons[key] = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(style)
        return icons[key]
    }

    /// Files of a kind share one.
    private func icon(of path: String) -> NSImage? {
        guard let paper else { return nil }
        let key = "\(FileIconName.file(at: path)) \(paper.palette.name)"
        if let known = icons[key] { return known }
        let renderer = ImageRenderer(content: FileIcon(path: path)
            .environment(\.palette, paper.palette).environment(\.colorScheme, paper.palette.isDark ? .dark : .light))
        renderer.scale = window?.backingScaleFactor ?? 2
        icons[key] = renderer.nsImage
        return icons[key]
    }

    private func paint(_ dirty: CGRect, in context: CGContext) {
        guard let colors, let type else { return }
        context.setFillColor(colors.background)
        context.fill(dirty)
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)

        for part in parts[firstPart(below: dirty.minY)...] {
            guard part.top < dirty.maxY else { break }
            color(part)
            let coloring = coloring[part.file.path].flatMap { $0.file == part.file ? $0 : nil }
            let first = max(0, (part.edges.partition { $0 > dirty.minY - part.top }) - 1)
            guard first < part.rows.count else {
                if part.rows.isEmpty, !part.isFolded { explain(part, with: colors, in: context) }
                continue
            }
            for index in first..<part.rows.count {
                let frame = CGRect(
                    x: 0, y: part.top + part.edges[index], width: bounds.width, height: part.edges[index + 1] - part.edges[index]
                )
                guard frame.minY < dirty.maxY else { break }
                let showsWords = page?.style.showsWordChanges == true
                let look = Look(
                    path: part.file.path, gutter: part.gutter, highlights: coloring?.highlights ?? .none,
                    words: showsWords ? coloring?.words ?? .none : .none, type: type, colors: colors
                )
                switch part.rows[index] {
                case .line(let line):
                    let numbers = part.gutter.hasOneNumber ? [line.newNumber ?? line.oldNumber] : [line.oldNumber, line.newNumber]
                    paint(line, numbers: numbers, look: look, in: frame, context)
                case .pair(let pair):
                    let side = (frame.width - 1) / 2
                    let (old, new) = (
                        CGRect(x: 0, y: frame.minY, width: side, height: frame.height),
                        CGRect(x: side + 1, y: frame.minY, width: side, height: frame.height)
                    )
                    paint(pair.old, numbers: [pair.old?.oldNumber], look: look, in: old, context)
                    paint(pair.new, numbers: [pair.new?.newNumber], look: look, in: new, context)
                    context.setFillColor(colors.divider)
                    context.fill(CGRect(x: side, y: frame.minY, width: 1, height: frame.height))
                case .gap(let gap):
                    paint(gap, in: part.file, gutter: part.gutter, colors: colors, in: frame, context)
                case .comment, .draft, .discussion: break
                }
            }
        }
    }

    private struct Look {
        let path: String
        let gutter: Gutter
        let highlights: SyntaxHighlights
        let words: WordChanges
        let type: CodeType
        let colors: Colors
    }

    private func paint(_ line: DiffLine?, numbers: [Int?], look: Look, in frame: CGRect, _ context: CGContext) {
        let (gutter, colors) = (look.gutter, look.colors)
        guard let line else {
            context.setFillColor(colors.empty)
            return context.fill(frame)
        }
        let (shade, ink, sign): (CGColor?, CGColor, String) = switch line.kind {
        case .unchanged: (nil, colors.secondary, "")
        case .added: (colors.addedLine, colors.added, "+")
        case .removed: (colors.removedLine, colors.removed, "−")
        }
        if let shade {
            context.setFillColor(shade)
            context.fill(frame)
        }

        let top = frame.minY + LineRow.margin
        let baseline = top + look.type.ascent
        let code = frame.minX + gutter.width
        for (index, number) in numbers.enumerated() {
            guard let number else { continue }
            let end = code - gutter.sign - gutter.number * CGFloat(numbers.count - 1 - index) - 10
            write(String(number), paper!.numberFont, ink, endingAt: end, baseline, context)
        }
        if !sign.isEmpty { write(sign, look.type.font, ink, at: code - gutter.sign, baseline, context) }

        TypesetCode(
            line, in: look.highlights, changes: look.words[line.id], matches: matches?.ranges(at: line.id, in: look.path) ?? [],
            type: look.type, width: frame.maxX - code
        ).draw(at: CGPoint(x: code, y: top), in: context)
    }

    private func paint(_ gap: Gap, in file: ChangedFile, gutter: Gutter, colors: Colors, in frame: CGRect, _ context: CGContext) {
        context.setFillColor(colors.gap)
        context.fill(frame)
        let title = gap.count.map { $0 == 1 ? "1 unchanged line" : "\($0) unchanged lines" } ?? "Rest of the file"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular) as CTFont
        var x = frame.minX + gutter.width
        x += write(title, font, colors.secondary, at: x, baseline(of: font, around: frame.midY), context) + 10
        if let words = gap.context, let paper {
            let line = CTLine.of(words, paper.contextFont, colors.gapContext)
            // The margin, and the space before the empty room at the end.
            line.cut(to: frame.maxX - 10 - 10 - x, ending: CTLine.of("…", paper.contextFont, colors.gapContext))
                .draw(at: x, baseline(of: paper.contextFont, around: frame.midY), in: context)
        }

        let arrows = GapRow.arrows(for: gap, in: file)
        let arrowsStart = frame.minX + (gutter.width - gutter.sign - GapRow.Arrow.width * CGFloat(arrows.count)) / 2
        for (index, arrow) in arrows.enumerated() {
            guard let paper, let image = symbol(arrow.symbol, size: 9, .bold, paper.palette.secondaryText) else { continue }
            let middle = CGPoint(x: arrowsStart + GapRow.Arrow.width * (CGFloat(index) + 0.5), y: frame.midY)
            draw(image, around: middle, width: image.alignmentRect.width)
        }
    }

    /// The way views are rounded: up, to the next pixel.
    private func onPixels(_ length: CGFloat) -> CGFloat { (length * scale - 0.01).rounded(.up) / scale }

    private func baseline(of font: CTFont, around middle: CGFloat) -> CGFloat {
        let (ascent, height) = CodeType.measures(of: font)
        return onPixels(middle - height / 2) + ascent
    }

    /// - Parameter width: What counts for the middle, when that isn't all of it.
    private func draw(_ image: NSImage, around middle: CGPoint, width: CGFloat? = nil) {
        let size = image.size
        image.draw(
            in: CGRect(x: onPixels(middle.x - (width ?? size.width) / 2), y: onPixels(middle.y - size.height / 2), width: size.width, height: size.height),
            from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
        )
    }

    private func explain(_ part: Part, with colors: Colors, in context: CGContext) {
        write(
            part.file.explanationWithoutLines, NSFont.systemFont(ofSize: 13) as CTFont, colors.secondary,
            at: 20, part.top + WindowLayout.headerHeight + 32, context
        )
    }

    @discardableResult
    private func write(
        _ text: String, _ font: CTFont, _ color: CGColor, at start: CGFloat = 0, endingAt end: CGFloat? = nil,
        _ baseline: CGFloat, _ context: CGContext
    ) -> CGFloat {
        let line = CTLine.of(text, font, color)
        let width = onPixels(line.width)
        line.draw(at: end.map { $0 - width } ?? start, baseline, in: context)
        return width
    }
}

private extension CTLine {
    static func of(_ text: String, _ font: CTFont, _ color: CGColor) -> CTLine {
        let attributes = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color] as CFDictionary
        return CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, text as CFString, attributes))
    }

    var width: CGFloat { CTLineGetTypographicBounds(self, nil, nil, nil) }

    func cut(to width: CGFloat, ending: CTLine) -> CTLine { CTLineCreateTruncatedLine(self, width, .end, ending) ?? self }

    func draw(at x: CGFloat, _ baseline: CGFloat, in context: CGContext) {
        context.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(self, context)
    }
}

private extension [CGFloat] {
    /// The first index past a point, in numbers that only go up.
    func partition(_ isPast: (CGFloat) -> Bool) -> Int {
        var (low, high) = (0, count)
        while low < high {
            let middle = (low + high) / 2
            if isPast(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}

/// Paints itself once, and keeps that until it is told that it changed.
///
/// It has its own memory to paint in. AppKit would hand out new memory each time, twice as much of
/// it as these colours need, and hold on to the old for a while.
private final class PaintedView: NSView {
    var paint: (CGContext) -> Void = { _ in }
    private var surfaces: [IOSurface] = []

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        clipsToBounds = true
        layer?.isOpaque = true
        layer?.contentsGravity = .topLeft
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// Clicks are for what is around it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }

    override func updateLayer() {
        let scale = window?.backingScaleFactor ?? 2
        let (width, height) = (Int((bounds.width * scale).rounded(.up)), Int((bounds.height * scale).rounded(.up)))
        guard width > 0, height > 0, let surface = surface(width, height), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }

        surface.lock(options: [], seed: nil)
        defer { surface.unlock(options: [], seed: nil) }
        guard let context = CGContext(
            data: surface.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: surface.bytesPerRow,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)

        // Pictures are drawn through AppKit.
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        paint(context)
        NSGraphicsContext.restoreGraphicsState()

        layer?.contentsScale = scale
        layer?.contents = surface
    }

    /// One that isn't on screen, or what is being painted would show halfway.
    private func surface(_ width: Int, _ height: Int) -> IOSurface? {
        surfaces.removeAll { $0.width != width || $0.height != height }
        let shown = layer?.contents as? IOSurface
        if let free = surfaces.first(where: { $0 !== shown && !$0.isInUse }) { return free }

        guard let new = IOSurface(properties: [
            .width: width, .height: height, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA,
        ]) else { return nil }
        if let space = CGColorSpace(name: CGColorSpace.sRGB)?.copyPropertyList() { new.setAttachment(space, forKey: kIOSurfaceColorSpace as String) }
        // Two are enough: one to look at and one to paint.
        surfaces = surfaces.suffix(1) + [new]
        return new
    }
}
