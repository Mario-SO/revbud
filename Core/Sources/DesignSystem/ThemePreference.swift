import Appearance
import SwiftUI

extension View {
    /// Applies the theme the person picked, with its light or dark look for the system's own
    /// controls. Those are tinted like text: `pen` is for the reviewer's marks and
    /// `MainActionStyle`.
    public func usesPreferredPalette() -> some View {
        modifier(PreferredPalette())
    }
}

private struct PreferredPalette: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @PreferredTheme private var theme

    func body(content: Content) -> some View {
        let palette = theme.palette(systemIsDark: colorScheme == .dark)

        content
            .environment(\.palette, palette)
            .tint(Color(palette.text))
            .looks(theme.matchesSystem ? nil : palette.isDark ? .dark : .light)
    }
}

private extension View {
    /// Makes the system's controls light or dark, or leaves that to the system.
    func looks(_ scheme: ColorScheme?) -> some View {
        #if os(macOS)
        // `preferredColorScheme(nil)` doesn't let go of a look it set before on the Mac. This
        // does, and it covers menus and the colour panel too.
        onChange(of: scheme, initial: true) {
            NSApp.appearance = scheme.flatMap { NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) }
        }
        #else
        preferredColorScheme(scheme)
        #endif
    }
}

/// The theme choice as it is kept, for the screens that change it.
@MainActor @propertyWrapper
public struct PreferredTheme: DynamicProperty {
    private static let standard = ThemeChoice()

    @AppStorage("matchesSystem") private var matchesSystem = Self.standard.matchesSystem
    @AppStorage("theme") private var single = Self.standard.single.name
    @AppStorage("lightTheme") private var light = Self.standard.light.name
    @AppStorage("darkTheme") private var dark = Self.standard.dark.name
    @AppStorage("accent") private var accent = Self.standard.accent

    public init() {}

    public var wrappedValue: ThemeChoice {
        get {
            ThemeChoice(matchesSystem: matchesSystem, single: single, light: light, dark: dark, accent: accent)
        }
        nonmutating set {
            matchesSystem = newValue.matchesSystem
            single = newValue.single.name
            light = newValue.light.name
            dark = newValue.dark.name
            accent = newValue.accent
        }
    }

    public var projectedValue: Binding<ThemeChoice> {
        Binding { wrappedValue } set: { wrappedValue = $0 }
    }
}

/// Rows for choosing the theme in a plain settings form, for apps without a gallery.
public struct PalettePreference: View {
    @PreferredTheme private var theme
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        Toggle("Match the system", isOn: Binding { theme.matchesSystem } set: {
            theme.setMatchesSystem($0, systemIsDark: colorScheme == .dark)
        })
        if theme.matchesSystem {
            picker("Light theme", of: PaletteCollection.all.filter { !$0.isDark }, chosen: theme.light)
            picker("Dark theme", of: PaletteCollection.all.filter(\.isDark), chosen: theme.dark)
        } else {
            picker("Theme", of: PaletteCollection.all, chosen: theme.single)
        }
    }

    private func picker(_ title: LocalizedStringKey, of palettes: [Palette], chosen: Palette) -> some View {
        Picker(title, selection: Binding { chosen } set: { theme.choose($0) }) {
            ForEach(palettes) { Text($0.name).tag($0) }
        }
    }
}
