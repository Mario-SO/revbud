import Appearance
import DesignSystem
import SwiftUI

/// The colour of the reviewer's marks: the theme's own, one of a few that work, or any other.
struct AccentRow: View {
    @Binding var theme: ThemeChoice

    @Environment(\.colorScheme) private var colorScheme

    private let options = [Accent.themesOwn] + Accent.presets.map { .color($0.color) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LabeledContent {
                Text(theme.accent.name).foregroundStyle(.palette(\.secondaryText))
            } label: {
                Text("Accent")
                Text("Colors your marks, comment numbers and the main button.")
                    .foregroundStyle(.palette(\.secondaryText))
            }

            HStack(spacing: 11) {
                HStack(spacing: 11) {
                    ForEach(options, id: \.self) { accent in
                        swatch(accent)
                        if accent == .themesOwn { Divider().frame(height: 18) }
                    }
                }
                .choosing(isCustom ? nil : theme.accent, from: options, columns: options.count) {
                    theme.accent = $0
                }
                .accessibilityLabel("Accent")

                Spacer(minLength: 0)

                Text("Custom")
                    .foregroundStyle(.palette(isCustom ? \.text : \.secondaryText))
                    .accessibilityHidden(true)
                ColorPicker("Custom accent", selection: custom, supportsOpacity: false)
                    .labelsHidden()
            }
            .padding(.horizontal, 4)
        }
        .padding(.vertical, 4)
    }

    /// Shows what the accent becomes in this theme, which may be lighter or darker than its name.
    private func swatch(_ accent: Accent) -> some View {
        Button { theme.accent = accent } label: {
            Circle()
                .fill(Color(pen(for: accent)))
                .strokeBorder(.palette(\.text).opacity(0.15), lineWidth: 0.5)
                .frame(width: 18, height: 18)
                .choiceRing(accent, isChosen: accent == theme.accent, in: .circle)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .help(accent.name)
        .accessibilityLabel(accent.name)
        .accessibilityAddTraits(accent == theme.accent ? .isSelected : [])
    }

    private func pen(for accent: Accent) -> HexColor {
        var theme = theme
        theme.accent = accent
        return theme.palette(systemIsDark: colorScheme == .dark).pen
    }

    private var isCustom: Bool { !options.contains(theme.accent) }

    private var custom: Binding<Color> {
        Binding { Color(pen(for: theme.accent)) } set: { color in
            guard let picked = NSColor(color).usingColorSpace(.sRGB) else { return }
            theme.accent = .color(HexColor(
                red: picked.redComponent, green: picked.greenComponent, blue: picked.blueComponent
            ))
        }
    }
}

private extension Accent {
    var name: String {
        switch self {
        case .themesOwn: "Theme’s own"
        case .color(let color): preset?.name ?? color.text
        }
    }
}
