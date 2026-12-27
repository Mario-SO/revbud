import Appearance
import DesignSystem
import SwiftUI

/// Every theme of one kind, each drawn in its own colours.
struct ThemeGallery: View {
    private static let columns = 3

    let title: LocalizedStringKey
    let palettes: [Palette]
    @Binding var theme: ThemeChoice
    var spacing: CGFloat = 16

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: spacing), count: Self.columns), spacing: 14) {
            ForEach(palettes) { palette in
                ThemeCard(palette: theme.accent.applied(to: palette), isChosen: theme.isChosen(palette)) {
                    theme.choose(palette)
                }
            }
        }
        .padding(8)
        .choosing(palettes.first(where: theme.isChosen)?.name, from: palettes.map(\.name), columns: Self.columns) { name in
            palettes.first { $0.name == name }.map { theme.choose($0) }
        }
        .accessibilityLabel(title)
    }
}

private struct ThemeCard: View {
    let palette: Palette
    let isChosen: Bool
    let choose: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 9) {
                ThemePreview()
                    .environment(\.palette, palette)
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(.palette(\.text).opacity(0.14)) }
                    .overlay(alignment: .bottomTrailing) { if isChosen { check.environment(\.palette, palette) } }
                    .choiceRing(palette.name, isChosen: isChosen, in: shape)
                Text(palette.name)
                    .font(.callout)
                    .fontWeight(isChosen ? .semibold : .regular)
                    .foregroundStyle(.palette(isChosen ? \.text : \.secondaryText))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .accessibilityLabel(palette.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var check: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 8, weight: .heavy))
            .foregroundStyle(.palette(\.surface))
            .frame(width: 16, height: 16)
            .background(.palette(\.text), in: .circle)
            .padding(5)
    }
}
