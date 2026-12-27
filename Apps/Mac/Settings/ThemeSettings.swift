import Appearance
import DesignSystem
import SwiftUI

/// The theme and the accent. A choice shows in every window at once.
struct ThemeSettings: View {
    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Form {
            Section {
                Toggle(isOn: matchesSystem) {
                    Text("Match the system")
                    Text("Use a light and a dark theme, and switch when your Mac does.")
                        .foregroundStyle(.palette(\.secondaryText))
                }
                AccentRow(theme: $theme)
            }

            gallery("Dark", isDark: true)
            gallery("Light", isDark: false)
        }
    }

    private func gallery(_ title: LocalizedStringKey, isDark: Bool) -> some View {
        Section {
            ThemeGallery(
                title: title,
                palettes: PaletteCollection.all.filter { $0.isDark == isDark },
                theme: $theme
            )
        } header: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                if theme.matchesSystem, isDark == (colorScheme == .dark) {
                    Text("In use now")
                        .fontWeight(.regular)
                        .foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
    }

    private var matchesSystem: Binding<Bool> {
        Binding { theme.matchesSystem } set: {
            theme.setMatchesSystem($0, systemIsDark: colorScheme == .dark)
        }
    }
}
