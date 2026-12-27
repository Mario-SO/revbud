/// The theme the person picked. It stays put whatever the system does, unless they ask to match
/// the system. Only then are there two, one for light and one for dark.
public struct ThemeChoice: Hashable, Sendable {
    public private(set) var matchesSystem = false
    public private(set) var single = PaletteCollection.dark
    public private(set) var light = PaletteCollection.light
    public private(set) var dark = PaletteCollection.dark
    public var accent = Accent.themesOwn

    public init() {}

    /// Reads a choice that was kept as names. A name that means nothing, or a dark palette in
    /// the place of a light one, gives way to the default.
    public init(matchesSystem: Bool, single: String, light: String, dark: String, accent: Accent) {
        let palettes = PaletteCollection.all

        self.matchesSystem = matchesSystem
        self.single = palettes.first { $0.name == single } ?? self.single
        self.light = palettes.first { $0.name == light && !$0.isDark } ?? self.light
        self.dark = palettes.first { $0.name == dark && $0.isDark } ?? self.dark
        self.accent = accent
    }

    /// The palette to draw with, accent included.
    public func palette(systemIsDark: Bool) -> Palette {
        accent.applied(to: base(systemIsDark: systemIsDark))
    }

    public func isChosen(_ palette: Palette) -> Bool {
        matchesSystem ? [light.name, dark.name].contains(palette.name) : single.name == palette.name
    }

    public mutating func choose(_ palette: Palette) {
        guard matchesSystem else { return single = palette }

        if palette.isDark { dark = palette } else { light = palette }
    }

    /// Starts from what is on screen in both directions, so the switch alone changes as little
    /// as it can.
    public mutating func setMatchesSystem(_ matches: Bool, systemIsDark: Bool) {
        guard matches != matchesSystem else { return }

        let current = base(systemIsDark: systemIsDark)
        matchesSystem = matches
        choose(current)
    }

    private func base(systemIsDark: Bool) -> Palette {
        guard matchesSystem else { return single }
        return systemIsDark ? dark : light
    }
}
