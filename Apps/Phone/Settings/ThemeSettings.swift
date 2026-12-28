import Appearance
import DesignSystem
import SwiftUI

struct ThemeSettings: View {
    @PreferredTheme private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                MatchingToggle()
                AccentPicker()
                ThemeGallery(isDark: true)
                ThemeGallery(isDark: false)
            }
            .padding(20)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(.palette(\.surface))
        .foregroundStyle(.palette(\.text))
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: theme)
    }
}

struct MatchingToggle: View {
    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Toggle(isOn: Binding { theme.matchesSystem } set: { theme.setMatchesSystem($0, systemIsDark: colorScheme == .dark) }) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Match the system")
                Text(theme.matchesSystem ? "Pick one dark and one light theme." : "One theme, day and night.")
                    .font(.footnote).foregroundStyle(.palette(\.secondaryText))
            }
        }
    }
}

/// The colour of the reviewer's marks: the theme's own, or another.
private struct AccentPicker: View {
    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme

    private let options = [Accent.themesOwn] + Accent.presets.map { .color($0.color) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your marks").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                ForEach(options, id: \.self) { accent in
                    Button { theme.accent = accent } label: {
                        Circle()
                            .fill(Color(pen(for: accent)))
                            .frame(width: 30, height: 30)
                            .overlay { if accent == .themesOwn { Image(systemName: "paintpalette.fill").font(.caption2).foregroundStyle(.palette(\.surface)) } }
                            .padding(4)
                            .overlay { if accent == theme.accent { Circle().strokeBorder(.palette(\.text), lineWidth: 2) } }
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.pressed)
                    .accessibilityLabel(accent.preset?.name ?? "The theme’s own")
                    .accessibilityAddTraits(accent == theme.accent ? .isSelected : [])
                }
            }
        }
    }

    /// Shows what it becomes in this theme, which may be lighter or darker than its name.
    private func pen(for accent: Accent) -> HexColor {
        var theme = theme
        theme.accent = accent
        return theme.palette(systemIsDark: colorScheme == .dark).pen
    }
}

/// Themes, each drawn in its own colours.
struct ThemeGallery: View {
    let isDark: Bool

    @PreferredTheme private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isDark ? "Dark" : "Light").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 14)], spacing: 16) {
                ForEach(PaletteCollection.all.filter { $0.isDark == isDark }) { palette in
                    ThemeCard(palette: theme.accent.applied(to: palette), isChosen: theme.isChosen(palette)) { theme.choose(palette) }
                }
            }
        }
    }
}

struct ThemeCard: View {
    let palette: Palette
    let isChosen: Bool
    let choose: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 8) {
                picture
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(Color(palette.text).opacity(0.14)) }
                    .padding(4)
                    .overlay { if isChosen { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.palette(\.text), lineWidth: 2) } }
                Text(palette.name)
                    .font(.footnote.weight(isChosen ? .semibold : .regular))
                    .foregroundStyle(.palette(isChosen ? \.text : \.secondaryText))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.pressed)
        .accessibilityLabel(palette.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// revbud in miniature: code, a mark with its number, and the bar.
    private var picture: some View {
        Canvas { [palette] context, size in
            func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ color: HexColor, _ opacity: Double = 1) {
                context.fill(Path(roundedRect: CGRect(x: x, y: y, width: width, height: 4), cornerRadius: 2), with: .color(Color(color).opacity(opacity)))
            }
            func band(_ y: CGFloat, _ color: HexColor) {
                context.fill(Path(CGRect(x: 0, y: y - 4, width: size.width, height: 12)), with: .color(Color(color).opacity(0.16)))
            }
            bar(16, 14, 22, palette.color(for: .keyword)); bar(42, 14, 30, palette.color(for: .function))
            band(26, palette.removed); bar(22, 26, 40, palette.color(for: .string))
            band(38, palette.added); bar(22, 38, 18, palette.color(for: .type)); bar(44, 38, 34, palette.color(for: .string))
            band(50, palette.added); bar(22, 50, 46, palette.text, 0.8)

            var bracket = Path()
            bracket.move(to: CGPoint(x: 9, y: 35)); bracket.addLine(to: CGPoint(x: 6, y: 35))
            bracket.addLine(to: CGPoint(x: 6, y: 67)); bracket.addLine(to: CGPoint(x: 14, y: 67))
            context.stroke(bracket, with: .color(Color(palette.pen)), lineWidth: 1.5)
            context.fill(Path(ellipseIn: CGRect(x: 14, y: 62, width: 10, height: 10)), with: .color(Color(palette.pen)))
            bar(29, 65, 48, palette.text, 0.7)

            let pill = CGRect(x: size.width / 2 - 26, y: size.height - 19, width: 38, height: 12)
            context.fill(Path(roundedRect: pill, cornerRadius: 6), with: .color(Color(palette.text).opacity(0.18)))
            context.fill(Path(ellipseIn: CGRect(x: pill.maxX + 3, y: pill.minY, width: 12, height: 12)), with: .color(Color(palette.pen)))
        }
        .frame(height: 104)
        .background(Color(palette.background))
    }
}
