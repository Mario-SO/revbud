import DesignSystem
import SwiftUI

/// Something written in Markdown on GitHub.
struct ProseView: View, Equatable {
    let text: String
    /// Leaves the rest out. `isCut` says whether there is any.
    var mostBlocks = Int.max
    /// Whether it is there to be read by itself. Between lines of code there is less room.
    var isRoomy = false

    static func isCut(_ text: String, after mostBlocks: Int) -> Bool { Prose(text).blocks.count > mostBlocks }

    var body: some View { ProseBlocks(blocks: Prose(text).blocks.prefix(mostBlocks), isRoomy: isRoomy) }
}

private struct ProseBlocks: View {
    let blocks: ArraySlice<Prose.Block>
    let isRoomy: Bool

    private var size: CGFloat { isRoomy ? 13.5 : 13 }
    private var gap: CGFloat { isRoomy ? 12 : 9 }

    var body: some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(blocks.stretches, id: \.startIndex) { stretch in
                if let quote = stretch.first?.quote {
                    ProseQuotation(alert: quote.alert) { list(stretch) }
                } else {
                    list(stretch)
                }
            }
        }
        .lineSpacing(isRoomy ? 4.5 : 2)
        // Softer than the headings, which people look for first.
        .foregroundStyle(.palette(\.text).opacity(0.86))
        .textSelection(.enabled)
        .tint(PaletteStyle.palette(\.link))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func list(_ blocks: ArraySlice<Prose.Block>) -> some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(blocks.indices, id: \.self) { index in
                view(for: blocks[index].content)
                    .padding(.top, index == blocks.startIndex ? 0 : blocks[index].content.space(under: blocks[index - 1].content, gap: gap))
            }
        }
    }

    @ViewBuilder
    private func view(for content: Prose.Content) -> some View {
        switch content {
        case .paragraph(let words):
            ProseText(words, size: size)
        case .heading(let words, let level):
            ProseText(words, size: size + (level == 1 ? 5.5 : level == 2 ? 3.5 : 1.5))
                .fontWeight(.bold)
                .foregroundStyle(.palette(\.text))
        case .item(let words, let marker, let depth):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                ItemMarker(marker: marker, depth: depth).frame(minWidth: 14, alignment: .trailing)
                ProseText(words, size: size)
            }
            .padding(.leading, CGFloat(depth) * 18)
        case .code(let code, let language):
            CodeBlock(code: code, language: language)
        case .table(let rows):
            ProseTable(rows, size: 12)
        case .rule:
            Rectangle().fill(.palette(\.text).opacity(0.12)).frame(height: 1).padding(.vertical, 4)
        case .section(let title, let prose):
            FoldedSection(title: title, prose: prose, isRoomy: isRoomy)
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
                Text(language ?? "Code").font(.system(size: 11, design: language == nil ? .default : .monospaced))
                Spacer()
                QuietButton(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "square.on.square") {
                    code.copy()
                    isCopied = true
                }
                .focusable(false)
            }
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.leading, 11)
            .padding(.trailing, 3)
            .frame(height: 28)

            ScrollView(.horizontal) {
                CodeSnippet(code, language: language)
                    .font(.system(size: 11.5, design: .monospaced))
                    .fixedSize()
                    .padding(.horizontal, 11)
                    .padding(.bottom, 10)
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .background(.palette(\.text).opacity(0.04))
        .bordered()
        .task(id: isCopied) {
            guard isCopied, (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
            isCopied = false
        }
    }
}

private struct ItemMarker: View {
    let marker: Prose.Marker?
    let depth: Int

    var body: some View {
        switch marker {
        case .dot: Text(depth == 0 ? "•" : "◦").fontWeight(.heavy)
        case .number(let number): Text("\(number).").monospacedDigit().foregroundStyle(.palette(\.secondaryText))
        case .box(let isChecked):
            Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                .font(.system(size: 12))
                .foregroundStyle(.palette(isChecked ? \.link : \.secondaryText))
                .accessibilityLabel(isChecked ? "Done" : "Not done")
        case nil: Color.clear.frame(height: 1)
        }
    }
}

/// Opens at a click, the way it does on GitHub.
private struct FoldedSection: View {
    let title: String
    let prose: Prose
    let isRoomy: Bool

    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FoldButton(title: title, isOpen: isOpen) { isOpen.toggle() }
                .fontWeight(.medium)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isOpen { ProseBlocks(blocks: prose.blocks[...], isRoomy: isRoomy).padding(.leading, 16).padding(.bottom, 12) }
        }
        .overlay(alignment: .top) { line }
        .overlay(alignment: .bottom) { line }
    }

    private var line: some View { Rectangle().fill(.palette(\.text).opacity(0.1)).frame(height: 1) }
}

/// A chevron and a few words that open what is under them.
struct FoldButton: View {
    let title: String
    let isOpen: Bool
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: isOpen)
                    .frame(width: 10)
                Text(title).multilineTextAlignment(.leading)
            }
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { isHovered = $0 }
        .accessibilityValue(isOpen ? "Open" : "Folded")
    }
}
