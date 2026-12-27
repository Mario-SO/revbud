import Appearance
import SwiftUI

extension View {
    /// Applies the palette the person picked for the current light or dark appearance. Controls
    /// are tinted like text: `pen` is for the reviewer's marks and `MainActionStyle`.
    public func usesPreferredPalette() -> some View {
        modifier(PreferredPalette())
    }
}

private struct PreferredPalette: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(PalettePreference.darkKey) private var dark = PaletteCollection.dark.name
    @AppStorage(PalettePreference.lightKey) private var light = PaletteCollection.light.name

    func body(content: Content) -> some View {
        content
            .environment(\.palette, palette)
            .tint(Color(palette.text))
    }

    private var palette: Palette {
        let isDark = colorScheme == .dark
        let name = isDark ? dark : light
        let fallback = isDark ? PaletteCollection.dark : PaletteCollection.light
        return PaletteCollection.all.first { $0.name == name && $0.isDark == isDark } ?? fallback
    }
}

/// Pickers for the dark and the light palette, to place in each app's settings.
public struct PalettePreference: View {
    static let darkKey = "darkPalette"
    static let lightKey = "lightPalette"

    @AppStorage(Self.darkKey) private var dark = PaletteCollection.dark.name
    @AppStorage(Self.lightKey) private var light = PaletteCollection.light.name

    public init() {}

    public var body: some View {
        picker("Dark palette", selection: $dark, isDark: true)
        picker("Light palette", selection: $light, isDark: false)
    }

    private func picker(_ title: LocalizedStringKey, selection: Binding<String>, isDark: Bool) -> some View {
        Picker(title, selection: selection) {
            ForEach(PaletteCollection.all.filter { $0.isDark == isDark }) { palette in
                Text(palette.name).tag(palette.name)
            }
        }
    }
}
