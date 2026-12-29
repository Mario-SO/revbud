import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// Stands for lines that aren't shown, and shows them. The arrows add some at the end they are
/// at; the words show them all.
struct GapRow: View {
    let gap: Gap
    let path: String

    @Environment(ReadingSession.self) private var session
    @Environment(\.gutter) private var gutter
    @Environment(\.codeStyle) private var codeStyle
    @State private var isHovered = false

    static let height: CGFloat = 28
    /// Where showing a few says as much as showing all.
    private static let few = 24

    /// Shows some of the lines, or all.
    struct Arrow: Hashable {
        static let width: CGFloat = 22

        let symbol: String
        let title: String
        /// Nil shows all the lines.
        let edge: GapEdge?
    }

    static func arrows(for gap: Gap, in file: ChangedFile?) -> [Arrow] {
        if let count = gap.count, count <= few { return [Arrow(symbol: "chevron.up.chevron.down", title: "Show these lines", edge: nil)] }
        let last = file?.hunks.last?.lines.last?.newNumber
        let isAtEnd = last.map { gap.start > $0 } ?? false

        var arrows: [Arrow] = []
        if gap.start > 1 { arrows.append(Arrow(symbol: "chevron.down", title: "Show more below the lines above", edge: .start)) }
        if gap.count != nil, gap.context != nil || !isAtEnd {
            arrows.append(Arrow(symbol: "chevron.up", title: "Show more above the lines below", edge: .end))
        }
        return arrows
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Self.arrows(for: gap, in: session.reader.pullRequest.file(at: path)), id: \.self) { arrow in
                    GapArrow(title: LocalizedStringKey(arrow.title), symbol: arrow.symbol) { session.open(gap, in: path, from: arrow.edge) }
                }
            }
            .frame(width: gutter.width - gutter.sign, alignment: .center)
            .frame(width: gutter.width, alignment: .leading)

            Button { session.open(gap, in: path) } label: {
                HStack(spacing: 10) {
                    Text(title)
                        .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                        .fixedSize()
                    if let context = gap.context {
                        Text(context)
                            .font(codeStyle.font(scaledBy: 0.86))
                            .foregroundStyle(.palette(\.secondaryText).opacity(0.8))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if session.arriving.contains(path) { ProgressView().controlSize(.mini) }
                }
                .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { isHovered = $0 }
            .help(gap.count == nil ? "Show the rest of the file" : "Show all of them")
        }
        .font(.system(size: 11.5).monospacedDigit())
        .padding(.trailing, 10)
        .background(.palette(\.raised).opacity(isHovered ? 1 : 0.6))
    }

    private var title: LocalizedStringKey {
        gap.count.map { "^[\($0) unchanged line](inflect: true)" } ?? "Rest of the file"
    }
}

private struct GapArrow: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                .frame(width: GapRow.Arrow.width, height: 20)
                .background(.palette(\.text).opacity(isHovered ? 0.1 : 0), in: .rect(cornerRadius: 5))
                // As tall as the row: just above or below the arrow is meant for it too.
                .frame(height: GapRow.height)
                .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .onHover { isHovered = $0 }
        .help(title)
    }
}
