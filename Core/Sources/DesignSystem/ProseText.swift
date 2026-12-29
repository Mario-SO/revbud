import Appearance
import SwiftUI

extension ArraySlice<Prose.Block> {
    /// What is in one quotation, or in none, stays together.
    public var stretches: [ArraySlice<Prose.Block>] {
        indices.reduce(into: []) { stretches, index in
            if let last = stretches.last, last.last?.quote == self[index].quote {
                stretches[stretches.count - 1] = self[last.startIndex...index]
            } else {
                stretches.append(self[index...index])
            }
        }
    }
}

extension Prose.Content {
    /// On top of the gap between any two blocks. Items of one list belong closer together, and a
    /// heading to what is under it.
    public func space(under above: Prose.Content, gap: CGFloat) -> CGFloat {
        switch (above, self) {
        case (.item, .item): -4
        case (.heading, _): -3
        case (_, .heading): 13
        // Their lines meet.
        case (.section, .section): -gap - 1
        default: 0
        }
    }
}

/// Words with their links and code in the app's own look.
public struct ProseText: View {
    private let words: Text
    private let size: CGFloat

    public init(_ words: AttributedString, size: CGFloat) {
        self.size = size
        func isCode(_ run: AttributedString.Runs.Run) -> Bool { run.inlinePresentationIntent?.contains(.code) == true }

        let runs = Array(words.runs)
        self.words = runs.indices.reduce(Text(verbatim: "")) { text, index in
            var part = AttributedString(words[runs[index].range])
            if isCode(runs[index]) {
                part.font = .system(size: size * 0.88, design: .monospaced)
                return Text("\(text)\(Text(part).customAttribute(CodeChip()))")
            }
            // Room for the margins of the code on either side.
            if index + 1 < runs.count, isCode(runs[index + 1]) { part[part.characters.index(before: part.endIndex)..<part.endIndex].kern = 3.5 }
            if index > 0, isCode(runs[index - 1]), part.characters.first == " " {
                part[part.startIndex..<part.characters.index(after: part.startIndex)].kern = 2
            }
            return Text("\(text)\(Text(part))")
        }
    }

    public var body: some View {
        words.font(.system(size: size)).textRenderer(ChipRenderer()).fixedSize(horizontal: false, vertical: true)
    }
}

private struct CodeChip: TextAttribute {}

/// Puts something rounded behind code. A background of the text itself has corners and no margin.
private struct ChipRenderer: TextRenderer {
    @Environment(\.palette) private var palette

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            var chip: CGRect?
            func finish() {
                guard let rect = chip else { return }
                // Less on the right, where there may be a full stop.
                context.fill(Path(roundedRect: CGRect(x: rect.minX - 3.5, y: rect.minY - 1, width: rect.width + 5.5, height: rect.height + 2), cornerRadius: 4), with: .style(.palette(\.text).opacity(0.09)))
                chip = nil
            }
            for run in line {
                if run[CodeChip.self] == nil { finish() } else { chip = chip?.union(run.typographicBounds.rect) ?? run.typographicBounds.rect }
            }
            finish()
            context.draw(line)
        }
    }
}

extension View {
    /// The edge of a card, a table or a piece of code in a conversation.
    public func bordered(radius: CGFloat = 8) -> some View {
        clipShape(.rect(cornerRadius: radius)).overlay {
            RoundedRectangle(cornerRadius: radius).strokeBorder(.palette(\.text).opacity(0.11)).allowsHitTesting(false)
        }
    }
}

/// Something quoted, or something GitHub makes stand out.
public struct ProseQuotation<Content: View>: View {
    private let alert: Prose.Alert?
    private let content: Content

    public init(alert: Prose.Alert?, @ViewBuilder content: () -> Content) {
        self.alert = alert
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let alert {
                Label(alert.label, systemImage: alert.symbol)
                    .labelIconToTitleSpacing(5)
                    .fontWeight(.semibold)
                    .foregroundStyle(PaletteStyle.palette(alert.color))
            }
            content.foregroundStyle(.palette(alert == nil ? \.secondaryText : \.text))
        }
        .padding(.leading, 12)
        .padding(.vertical, 1)
        .overlay(alignment: .leading) {
            Capsule().fill(PaletteStyle.palette(alert?.color ?? \.secondaryText).opacity(alert == nil ? 0.4 : 0.8)).frame(width: 2.5)
        }
    }
}

/// It scrolls sideways when it is too wide.
public struct ProseTable: View {
    private let rows: [[AttributedString]]
    private let size: CGFloat

    public init(_ rows: [[AttributedString]], size: CGFloat) {
        self.rows = rows
        self.size = size
    }

    public var body: some View {
        let columns = rows.map(\.count).max() ?? 0

        ScrollView(.horizontal) {
            TableLayout(columns: columns) {
                ForEach(rows.indices, id: \.self) { row in
                    ForEach(0..<columns, id: \.self) { column in
                        ProseText(rows[row].indices.contains(column) ? rows[row][column] : AttributedString(), size: size)
                            .fontWeight(row == 0 ? .semibold : .regular)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(.palette(\.text).opacity(row == 0 ? 0.05 : 0))
                            .overlay(alignment: .top) {
                                if row > 0 { Rectangle().fill(.palette(\.text).opacity(0.1)).frame(height: 1) }
                            }
                    }
                }
            }
            .bordered()
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

/// Columns as wide as their words, up to a point where they wrap. A `Grid` that scrolls sideways
/// takes every row to be one line tall, and long ones lie over each other.
private struct TableLayout: Layout {
    let columns: Int

    private static let widest: CGFloat = 340

    private func measure(_ cells: Subviews) -> (widths: [CGFloat], heights: [CGFloat]) {
        guard columns > 0 else { return ([], []) }
        var widths = Array(repeating: CGFloat.zero, count: columns)
        for (index, cell) in cells.enumerated() {
            widths[index % columns] = max(widths[index % columns], min(cell.sizeThatFits(.unspecified).width.rounded(.up), Self.widest))
        }
        var heights = Array(repeating: CGFloat.zero, count: cells.count / columns)
        for (index, cell) in cells.enumerated() {
            let height = cell.sizeThatFits(.init(width: widths[index % columns], height: nil)).height
            heights[index / columns] = max(heights[index / columns], height)
        }
        return (widths, heights)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (widths, heights) = measure(subviews)
        return CGSize(width: widths.reduce(0, +), height: heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (widths, heights) = measure(subviews)
        var point = bounds.origin
        for (index, cell) in subviews.enumerated() {
            let (row, column) = index.quotientAndRemainder(dividingBy: columns)
            cell.place(at: point, proposal: .init(width: widths[column], height: heights[row]))
            point.x += widths[column]
            if column == columns - 1 { point = CGPoint(x: bounds.minX, y: point.y + heights[row]) }
        }
    }
}
