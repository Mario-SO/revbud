import DesignSystem
import SwiftUI

/// What was found. Its height depends on how much there is to choose from, never on how much was
/// found, so nothing moves while typing.
struct PaletteList: View {
    @Binding var search: PaletteSearch
    let run: (PaletteChoice) -> Void

    /// Where the pointer was last. Rows that slide under a still pointer must not be selected.
    @State private var pointer: CGPoint?

    private static let rowHeight: CGFloat = 32
    private static let titleHeight: CGFloat = 28
    private static let margin: CGFloat = 6

    var body: some View {
        let selected = search.selected?.id

        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(search.sections) { section in
                        if !section.choices.isEmpty { heading(section.title) }
                        ForEach(section.choices) { choice in
                            row(choice, isSelected: choice.id == selected)
                        }
                    }
                }
                .padding(.horizontal, Self.margin)
                .slimScrollBar()
            }
            .contentMargins(.vertical, Self.margin, for: .scrollContent)
            .frame(maxHeight: height)
            .overlay { if selected == nil { nothing } }
            .onChange(of: selected) {
                // The first row brings its heading along.
                scroll.scrollTo(search.isFirstSelected ? search.sections.first?.id : selected)
            }
            // Whatever is typed, the best find is at the top.
            .id(search.text)
        }
    }

    private var height: CGFloat {
        let rows = CGFloat(min(search.count, 11))
        return rows * Self.rowHeight + Self.titleHeight + Self.margin * 2
    }

    private func row(_ choice: PaletteChoice, isSelected: Bool) -> some View {
        Button { run(choice) } label: {
            PaletteRow(choice: choice)
                .padding(.horizontal, 10)
                .frame(height: Self.rowHeight)
                .background(.palette(\.text).opacity(isSelected ? 0.09 : 0), in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onContinuousHover(coordinateSpace: .global) { phase in
            guard case .active(let location) = phase else { return }
            if let pointer, pointer != location { search.select(choice) }
            pointer = location
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .id(choice.id)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: Self.titleHeight, maxHeight: Self.titleHeight, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .id(title)
    }

    private var nothing: some View {
        Text("Nothing matches “\(search.term)”")
            .font(.system(size: 13))
            .foregroundStyle(.palette(\.secondaryText))
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 16)
    }
}
