import Appearance
import DesignSystem
import SwiftUI

/// The theme, the accent and the type. A choice shows in every window at once, and in the sample,
/// which stays above the rows wherever they are scrolled to.
struct AppearanceSettings: View {
    private static let standard = CodeStyle()

    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.palette) private var palette
    @AppStorage(CodeStylePreference.fontName) private var fontName: String?
    @AppStorage(CodeStylePreference.size) private var size = Self.standard.size
    @AppStorage(CodeStylePreference.tabWidth) private var tabWidth = Self.standard.tabWidth
    @State private var showsDark: Bool?
    @State private var showsEveryTheme = false

    var body: some View {
        VStack(spacing: 0) {
            CodeSample(.marked)
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            form
        }
    }

    private var form: some View {
        let isDark = showsDark ?? palette.isDark
        let all = PaletteCollection.all.filter { $0.isDark == isDark }

        return Form {
            Section("Theme") {
                SettingSwitch(
                    "Match the system", "One dark and one light theme. Your Mac says which.",
                    symbol: "circle.lefthalf.filled", isOn: matchesSystem
                )
                .slimScrollBar()
                VStack(spacing: 8) {
                    HStack {
                        Picker("Themes", selection: Binding { isDark } set: { showsDark = $0 }) {
                            Text("Dark").tag(true)
                            Text("Light").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                        Spacer()
                        if theme.matchesSystem, isDark == (colorScheme == .dark) {
                            Text("In use now").foregroundStyle(.palette(\.secondaryText))
                        }
                    }
                    ThemeGallery(title: isDark ? "Dark" : "Light", palettes: showsEveryTheme ? all : few(of: all), theme: $theme)
                    Button(showsEveryTheme ? "Show fewer" : "Show all \(all.count) themes") { showsEveryTheme.toggle() }
                }
                .padding(.top, 4)
            }
            Section { AccentRow(theme: $theme) }
            Section("Code") {
                LabeledContent {
                    FontPicker(fontName: $fontName).fixedSize()
                } label: {
                    SettingLabel("Font", symbol: "textformat")
                }
                LabeledContent {
                    HStack(spacing: 8) {
                        Text("\(size, format: .number.precision(.fractionLength(0...1))) pt").monospacedDigit()
                        Stepper("Size", value: $size, in: CodeStyle.sizes, step: 0.5).labelsHidden()
                    }
                } label: {
                    SettingLabel("Size", symbol: "textformat.size")
                }
                Picker(selection: $tabWidth) {
                    ForEach([2, 4, 8], id: \.self) { Text($0, format: .number).tag($0) }
                } label: {
                    SettingLabel("Tab width", symbol: "arrow.right.to.line")
                }
                .pickerStyle(.segmented)
            }
        }
    }

    /// Two rows, so that what is under them isn't far. The chosen one is always there.
    private func few(of palettes: [Palette]) -> [Palette] {
        let first = palettes.prefix(6)
        guard let chosen = palettes.first(where: theme.isChosen), !first.contains(chosen) else { return Array(first) }
        return first.dropLast() + [chosen]
    }

    private var matchesSystem: Binding<Bool> {
        Binding { theme.matchesSystem } set: {
            theme.setMatchesSystem($0, systemIsDark: colorScheme == .dark)
        }
    }
}
