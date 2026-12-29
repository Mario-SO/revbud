import DesignSystem
import SwiftUI

/// What people write on GitHub, set for a narrow screen.
struct ProseView: View {
    private let blocks: ArraySlice<Prose.Block>
    private let isCut: Bool

    private static let gap: CGFloat = 11

    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = 15

    /// - Parameters:
    ///   - limit: How many blocks to show, where all of them would be too much.
    ///   - saysMore: Whether three dots stand for the rest. Not where a button does.
    init(_ prose: Prose, limit: Int? = nil, saysMore: Bool = true) {
        blocks = prose.blocks.prefix(limit ?? .max)
        isCut = saysMore && blocks.count < prose.blocks.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            ForEach(blocks.stretches, id: \.startIndex) { stretch in
                if let quote = stretch.first?.quote {
                    ProseQuotation(alert: quote.alert) { list(stretch) }
                } else {
                    list(stretch)
                }
            }
            if isCut { Text("…").foregroundStyle(.palette(\.secondaryText)) }
        }
        .font(.subheadline)
        .lineSpacing(2)
        .foregroundStyle(.palette(\.text))
        .tint(PaletteStyle.palette(\.link))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func list(_ blocks: ArraySlice<Prose.Block>) -> some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            ForEach(blocks.indices, id: \.self) { index in
                view(of: blocks[index].content)
                    .padding(.top, index == blocks.startIndex ? 0 : blocks[index].content.space(under: blocks[index - 1].content, gap: Self.gap))
            }
        }
    }

    @ViewBuilder
    private func view(of content: Prose.Content) -> some View {
        switch content {
        case .paragraph(let text): ProseText(text, size: size)
        case .heading(let text, let level):
            ProseText(text, size: size * (level == 1 ? 1.3 : level == 2 ? 1.2 : 1.07)).fontWeight(.semibold)
        case .item(let text, let marker, let depth):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                mark(marker, depth: depth).foregroundStyle(.palette(\.secondaryText)).frame(minWidth: 14, alignment: .trailing)
                ProseText(text, size: size)
            }
            .padding(.leading, CGFloat(depth) * 16)
        case .code(let code, let language): CodeBlock(code: code, language: language)
        case .table(let rows): ProseTable(rows, size: size * 0.87)
        case .rule: Rectangle().fill(.palette(\.text).opacity(0.12)).frame(height: 1).padding(.vertical, 4)
        case .section(let title, let prose): FoldedSection(title: title, prose: prose)
        }
    }

    @ViewBuilder
    private func mark(_ marker: Prose.Marker?, depth: Int) -> some View {
        switch marker {
        case .dot: Text(depth == 0 ? "•" : "◦")
        case .number(let number): Text("\(number).").monospacedDigit()
        case .box(let isChecked):
            Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                .foregroundStyle(.palette(isChecked ? \.link : \.secondaryText))
                .accessibilityLabel(isChecked ? "Done" : "Not done")
        case nil: Color.clear.frame(width: 1, height: 1)
        }
    }
}

private struct CodeBlock: View {
    let code: String
    let language: String?

    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language ?? "Code").font(.caption)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    isCopied = true
                } label: {
                    Label(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "square.on.square")
                        .labelStyle(.iconOnly)
                        .font(.footnote.weight(.medium))
                        .frame(width: 44, height: 36)
                        .contentShape(.rect)
                }
                .buttonStyle(.pressed)
                .sensoryFeedback(.success, trigger: isCopied) { _, isCopied in isCopied }
            }
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.leading, 12)

            ScrollView(.horizontal) {
                CodeSnippet(code, language: language)
                    .font(.caption.monospaced())
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .background(.palette(\.text).opacity(0.04))
        .bordered(radius: 10)
        .task(id: isCopied) {
            guard isCopied, (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
            isCopied = false
        }
    }
}

/// Opens at a tap, the way it does on GitHub.
private struct FoldedSection: View {
    let title: String
    let prose: Prose

    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isOpen.toggle() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right").font(.caption2.bold()).rotationEffect(.degrees(isOpen ? 90 : 0))
                    Text(title).fontWeight(.medium).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.palette(\.secondaryText))
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.pressed)
            .accessibilityValue(isOpen ? "Open" : "Folded")
            // Inside itself, so it can't be known how large it is.
            if isOpen { AnyView(ProseView(prose)).padding(.leading, 16).padding(.bottom, 12) }
        }
        .overlay(alignment: .top) { line }
        .overlay(alignment: .bottom) { line }
    }

    private var line: some View { Rectangle().fill(.palette(\.text).opacity(0.1)).frame(height: 1) }
}
