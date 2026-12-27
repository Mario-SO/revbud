import DesignSystem
import SwiftUI

/// Something written in Markdown on GitHub.
struct ProseView: View, Equatable {
    let text: String
    /// Leaves the rest out. `isCut` says whether there is any.
    var mostBlocks = Int.max

    static func isCut(_ text: String, after mostBlocks: Int) -> Bool { Prose(text).blocks.count > mostBlocks }

    var body: some View { ProseBlocks(blocks: Prose(text).blocks.prefix(mostBlocks)) }
}

private struct ProseBlocks: View {
    let blocks: ArraySlice<Prose.Block>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks.indices, id: \.self) { index in
                view(for: blocks[index].content)
                    .padding(.leading, blocks[index].isQuoted ? 11 : 0)
                    .overlay(alignment: .leading) {
                        if blocks[index].isQuoted { Capsule().fill(.palette(\.text).opacity(0.15)).frame(width: 3) }
                    }
                    // Items of one list belong closer together.
                    .padding(.top, isInSameList(index) ? -4 : 0)
            }
        }
        .textSelection(.enabled)
        .tint(PaletteStyle.palette(\.text))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func isInSameList(_ index: Int) -> Bool {
        guard index > blocks.startIndex else { return false }
        if case .item = blocks[index].content, case .item = blocks[index - 1].content { return true }
        return false
    }

    @ViewBuilder
    private func view(for content: Prose.Content) -> some View {
        switch content {
        case .paragraph(let words):
            ProseText(words)
        case .heading(let words, let level):
            ProseText(words)
                .font(.system(size: level <= 2 ? 14.5 : 13, weight: .semibold))
                .padding(.top, 4)
        case .item(let words, let marker, let depth):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                ItemMarker(marker: marker).frame(minWidth: 14, alignment: .trailing)
                ProseText(words)
            }
            .padding(.leading, CGFloat(depth) * 16)
        case .code(let code):
            ScrollView(.horizontal) {
                Text(code).font(.system(size: 11.5, design: .monospaced)).fixedSize().padding(9)
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .background(.palette(\.text).opacity(0.05), in: .rect(cornerRadius: 7))
        case .table(let rows):
            table(rows)
        case .rule:
            Rectangle().fill(.palette(\.text).opacity(0.1)).frame(height: 1)
        case .section(let title, let prose):
            FoldedSection(title: title, prose: prose)
        }
    }

    private func table(_ rows: [[AttributedString]]) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 6) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            ProseText(rows[row][column])
                                .fontWeight(row == 0 ? .semibold : .regular)
                                .frame(maxWidth: 260, alignment: .leading)
                        }
                    }
                    if row == 0 { Divider() }
                }
            }
            .font(.system(size: 12))
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

/// Words with their links and code in the app's own look.
private struct ProseText: View {
    private let words: AttributedString

    init(_ words: AttributedString) {
        var words = words
        for run in words.runs {
            if run.inlinePresentationIntent?.contains(.code) == true {
                words[run.range].font = .system(size: 11.5, design: .monospaced)
            }
            if run.link != nil { words[run.range].underlineStyle = .single }
        }
        self.words = words
    }

    var body: some View { Text(words).fixedSize(horizontal: false, vertical: true) }
}

private struct ItemMarker: View {
    let marker: Prose.Marker?

    var body: some View {
        switch marker {
        case .dot: Text("•")
        case .number(let number): Text("\(number).").monospacedDigit()
        case .box(let isChecked):
            Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                .font(.system(size: 11))
                .accessibilityLabel(isChecked ? "Done" : "Not done")
        case nil: Color.clear.frame(height: 1)
        }
    }
}

/// Opens at a click, the way it does on GitHub.
private struct FoldedSection: View {
    let title: String
    let prose: Prose

    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FoldButton(title: title, isOpen: isOpen) { isOpen.toggle() }
            if isOpen { ProseBlocks(blocks: prose.blocks[...]).padding(.leading, 16) }
        }
    }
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
