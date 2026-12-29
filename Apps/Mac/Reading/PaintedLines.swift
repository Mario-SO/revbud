import Appearance
import CoreText
import CoreVideo
import DesignSystem
import IOSurface
import PullRequests
import Reviews
import SwiftUI

/// Draws the lines, and stands in for `FileHeader` and `GapRow` while the page moves. Those have to
/// look the same to the pixel, or they would flicker when it rests.
extension DiffPage {
    struct Colors {
        let background, text, secondary, added, removed, addedLine, removedLine, empty, divider, separator, gap, gapContext, current: CGColor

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
            current = .of(palette.pen, opacity: 0.17)
        }
    }

    /// The same as `FileHeader`, but for what only a pointer needs.
    func paint(_ part: Part, in frame: CGRect, _ context: CGContext) {
        guard let colors, let paper = sight?.paper else { return }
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
        if pane.content == .everything {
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

        let isViewed = sight?.viewed.contains(file.path) == true
        let ink = isViewed ? paper.palette.text : paper.palette.secondaryText
        let box = symbol(isViewed ? "checkmark.square.fill" : "square", size: 11.5, .regular, ink)
        let plain = NSFont.systemFont(ofSize: 11.5) as CTFont
        let words = CTLine.of("Viewed", plain, .of(ink))
        let boxWidth: CGFloat = 13
        let viewedStart = frame.maxX - max(10, sight?.trailingInset ?? 0) - 7 - onPixels(words.width) - 5 - boxWidth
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

    func hasIcon(of path: String) -> Bool { sight.map { icons[iconKey(of: path, in: $0.paper.palette)] != nil } ?? true }

    private func iconKey(of path: String, in palette: Palette) -> String { "\(FileIconName.file(at: path)) \(palette.name)" }

    /// Files of a kind share one.
    @discardableResult
    func icon(of path: String) -> NSImage? {
        guard let paper = sight?.paper else { return nil }
        let key = iconKey(of: path, in: paper.palette)
        if let known = icons[key] { return known }
        let renderer = ImageRenderer(content: FileIcon(path: path)
            .environment(\.palette, paper.palette).environment(\.colorScheme, paper.palette.isDark ? .dark : .light))
        renderer.scale = window?.backingScaleFactor ?? 2
        icons[key] = renderer.nsImage
        return icons[key]
    }

    func paint(_ dirty: CGRect, in context: CGContext) {
        guard let colors, let type, let pen = sight?.paper.palette.pen else { return }
        context.setFillColor(colors.background)
        context.fill(dirty)
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)

        for part in parts[firstPart(below: dirty.minY)...] {
            guard part.top < dirty.maxY else { break }
            color(part)
            let coloring = coloring[part.file.path].flatMap { $0.file == part.file ? $0 : nil }
            let first = max(0, (part.edges.partitionPoint { $0 > dirty.minY - part.top }) - 1)
            guard first < part.rows.count else {
                if part.rows.isEmpty, !part.isFolded { explain(part, with: colors, in: context) }
                continue
            }
            for index in first..<part.rows.count {
                let frame = CGRect(
                    x: 0, y: part.top + part.edges[index], width: bounds.width, height: part.edges[index + 1] - part.edges[index]
                )
                guard frame.minY < dirty.maxY else { break }
                let showsWords = sight?.page.style.showsWordChanges == true
                let look = Look(
                    path: part.file.path, gutter: part.gutter, highlights: coloring?.highlights ?? .none,
                    words: showsWords ? coloring?.words ?? .none : .none, type: type, colors: colors,
                    marks: sight?.marks[part.file.path] ?? .none, pen: pen
                )
                switch part.rows[index] {
                case .line(let line):
                    let numbers = part.gutter.hasOneNumber ? [line.newNumber ?? line.oldNumber] : [line.oldNumber, line.newNumber]
                    paint(line, numbers: numbers, look: look, in: frame, context)
                    look.marks[line]?.paintBracket(beside: frame, in: look.pen, on: context)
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
                    look.marks[pair]?.paintBracket(beside: frame, in: look.pen, on: context)
                case .gap(let gap):
                    paint(gap, in: part.file, gutter: part.gutter, colors: colors, in: frame, context)
                // These are views, laid over the page.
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
        let marks: LineMarks
        let pen: HexColor
    }

    private func paint(_ line: DiffLine?, numbers: [Int?], look: Look, in frame: CGRect, _ context: CGContext) {
        let (gutter, colors) = (look.gutter, look.colors)
        guard let line, let numberFont = sight?.paper.numberFont else {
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
        if look.marks[line]?.stage == .current {
            context.setFillColor(colors.current)
            context.fill(frame)
        }

        let top = frame.minY + DiffRuler.lineMargin
        let baseline = top + look.type.ascent
        let code = frame.minX + gutter.width
        for (index, number) in numbers.enumerated() {
            guard let number else { continue }
            let end = code - gutter.sign - gutter.number * CGFloat(numbers.count - 1 - index) - 10
            write(String(number), numberFont, ink, endingAt: end, baseline, context)
        }
        if !sign.isEmpty { write(sign, look.type.font, ink, at: code - gutter.sign, baseline, context) }

        TypesetCode(
            line, in: look.highlights, changes: look.words[line.id], matches: sight?.matches?.ranges(at: line.id, in: look.path) ?? [],
            type: look.type, width: frame.maxX - code
        ).draw(at: CGPoint(x: code, y: top), in: context)
    }

    private func paint(_ gap: Gap, in file: ChangedFile, gutter: Gutter, colors: Colors, in frame: CGRect, _ context: CGContext) {
        context.setFillColor(colors.gap)
        context.fill(frame)
        let title = gap.count.map { $0 == 1 ? "1 unchanged line" : "\($0.formatted()) unchanged lines" } ?? "Rest of the file"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular) as CTFont
        var x = frame.minX + gutter.width
        x += write(title, font, colors.secondary, at: x, baseline(of: font, around: frame.midY), context) + 10
        if let words = gap.context, let paper = sight?.paper {
            let line = CTLine.of(words, paper.contextFont, colors.gapContext)
            // The margin, and the space before the empty room at the end.
            line.cut(to: frame.maxX - 10 - 10 - x, ending: CTLine.of("…", paper.contextFont, colors.gapContext))
                .draw(at: x, baseline(of: paper.contextFont, around: frame.midY), in: context)
        }

        let arrows = GapRow.arrows(for: gap, in: file)
        let arrowsStart = frame.minX + (gutter.width - gutter.sign - GapRow.Arrow.width * CGFloat(arrows.count)) / 2
        for (index, arrow) in arrows.enumerated() {
            guard let paper = sight?.paper, let image = symbol(arrow.symbol, size: 9, .bold, paper.palette.secondaryText) else { continue }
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

extension Array {
    /// The first index where a sorted sequence passes the given point.
    func partitionPoint(_ isPast: (Element) -> Bool) -> Int {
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
final class PaintedView: NSView {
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

    /// Right away, for what is about to change.
    func paintNow() {
        needsDisplay = false
        updateLayer()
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
