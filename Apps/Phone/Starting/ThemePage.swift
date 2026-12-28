import Appearance
import DesignSystem
import SwiftUI

/// Every theme. The page changes with the choice, so what one sees is what one gets.
struct ThemePage: View {
    let goOn: () -> Void

    @PreferredTheme private var theme
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Make it yours").font(.system(size: 34, weight: .bold)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                    Text("You can change it any time in Settings.").foregroundStyle(.palette(\.secondaryText))
                }
                .arrives(0)
                MatchingToggle().usesGreenSwitches().arrives(1)
                ThemeGallery(isDark: true).arrives(2)
                ThemeGallery(isDark: false).arrives(3)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .animation(.easeOut(duration: 0.25), value: palette)
        .sensoryFeedback(.selection, trigger: theme)
        .safeAreaBar(edge: .bottom) { TourButton(title: "Continue", action: goOn).padding(.horizontal, 24).padding(.bottom, 12) }
    }
}
