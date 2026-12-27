import Appearance
import DesignSystem
import SwiftUI

/// Every theme, with the whole window as its preview.
struct ThemePage: View {
    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.palette) private var palette
    @State private var showsDark: Bool?

    var body: some View {
        let isDark = showsDark ?? palette.isDark

        TourColumn("Make it yours", "Pick a theme. The window changes with it, so what you see is what you get.") {
            HStack {
                Picker("Themes", selection: Binding { isDark } set: { showsDark = $0 }) {
                    Text("Dark").tag(true)
                    Text("Light").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                Toggle("Match the system", isOn: matchesSystem)
            }
            .arrives(2)

            ThemeGallery(
                title: isDark ? "Dark" : "Light", palettes: PaletteCollection.all.filter { $0.isDark == isDark },
                theme: $theme, spacing: 12
            )
            // Its own margin is for the rings, which may reach into the page's.
            .padding(-8)
            .arrives(3)

            Text(theme.matchesSystem
                ? "Pick one dark and one light theme. Your Mac is \(colorScheme == .dark ? "dark" : "light") now."
                : "Your own accent, font and size are in Settings.")
                .font(.system(size: 13))
                .foregroundStyle(.palette(\.secondaryText))
            .arrives(4)
        }
    }

    private var matchesSystem: Binding<Bool> {
        Binding { theme.matchesSystem } set: {
            theme.setMatchesSystem($0, systemIsDark: colorScheme == .dark)
        }
    }
}
