import DesignSystem
import SwiftUI

/// What people write on GitHub, set for a narrow screen.
struct ProseView: View {
    private let blocks: ArraySlice<Prose.Block>
    private let isCut: Bool

    /// - Parameter limit: How many blocks to show, where all of them would be too much.
    init(_ prose: Prose, limit: Int? = nil) {
        blocks = prose.blocks.prefix(limit ?? .max)
        isCut = blocks.count < prose.blocks.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(of: block.content)
                    .padding(.leading, block.isQuoted ? 10 : 0)
                    .overlay(alignment: .leading) { if block.isQuoted { Capsule().fill(.palette(\.secondaryText).opacity(0.5)).frame(width: 2) } }
                    .opacity(block.isQuoted ? 0.8 : 1)
            }
            if isCut { Text("…").foregroundStyle(.palette(\.secondaryText)) }
        }
        .font(.subheadline)
        .foregroundStyle(.palette(\.text))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func view(of content: Prose.Content) -> some View {
        switch content {
        case .paragraph(let text): Text(text)
        case .heading(let text, let level): Text(text).font(level <= 2 ? .headline : .subheadline.bold()).padding(.top, 4)
        case .item(let text, let marker, let depth):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                mark(marker).foregroundStyle(.palette(\.secondaryText)).frame(minWidth: 12, alignment: .trailing)
                Text(text)
            }
            .padding(.leading, CGFloat(depth) * 14)
        case .code(let code):
            ScrollView(.horizontal) { Text(code).font(.caption.monospaced()).padding(10) }
                .scrollIndicators(.hidden)
                .background(.palette(\.background), in: .rect(cornerRadius: 8))
        case .table(let rows):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(rows.indices, id: \.self) { row in
                    Text(rows[row].map { String($0.characters) }.joined(separator: "  ·  ")).font(row == 0 ? .caption.bold() : .caption)
                }
            }
        case .rule: Rectangle().fill(.palette(\.text).opacity(0.12)).frame(height: 1)
        case .section(let title, let prose):
            DisclosureGroup(title) { ProseView(prose).padding(.top, 6) }.tint(PaletteStyle.palette(\.secondaryText))
        }
    }

    @ViewBuilder
    private func mark(_ marker: Prose.Marker?) -> some View {
        switch marker {
        case .dot: Text("•")
        case .number(let number): Text("\(number).").monospacedDigit()
        case .box(let isChecked): Image(systemName: isChecked ? "checkmark.square" : "square").font(.caption)
        case nil: Color.clear.frame(width: 1, height: 1)
        }
    }
}
