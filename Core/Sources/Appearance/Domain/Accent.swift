/// The colour the person marks with. Every theme brings one, and any other can take its place.
public enum Accent: Hashable, Sendable {
    case themesOwn
    case color(HexColor)

    /// Colours that are easy to tell apart in a row, and from one another in a diff.
    public static let presets = [
        Preset("Amber", red: 0xF8, green: 0xB7, blue: 0x3A),
        Preset("Orange", red: 0xF9, green: 0x8B, blue: 0x3C),
        Preset("Coral", red: 0xF7, green: 0x7C, blue: 0x6B),
        Preset("Pink", red: 0xF0, green: 0x7A, blue: 0xB4),
        Preset("Violet", red: 0xB2, green: 0x8C, blue: 0xF5),
        Preset("Indigo", red: 0x81, green: 0x8C, blue: 0xF8),
        Preset("Blue", red: 0x4F, green: 0xA0, blue: 0xF7),
        Preset("Teal", red: 0x3E, green: 0xC4, blue: 0xBB),
        Preset("Lime", red: 0xAE, green: 0xD5, blue: 0x4C),
        Preset("Slate", red: 0x94, green: 0x9D, blue: 0xAB),
    ]

    public struct Preset: Hashable, Sendable {
        public let name: String
        public let color: HexColor

        fileprivate init(_ name: String, red: Double, green: Double, blue: Double) {
            self.name = name
            self.color = HexColor(red: red / 255, green: green / 255, blue: blue / 255)
        }
    }

    /// The preset this is, or nil for the theme's own and for a colour the person mixed.
    public var preset: Preset? {
        Self.presets.first { .color($0.color) == self }
    }

    public func applied(to palette: Palette) -> Palette {
        switch self {
        case .themesOwn: palette
        case .color(let color): palette.withPen(color)
        }
    }
}

/// Written as `theme` or `#F5C451`, which is how it is kept.
extension Accent: RawRepresentable {
    public init?(rawValue: String) {
        if rawValue == "theme" {
            self = .themesOwn
        } else if let color = HexColor(rawValue) {
            self = .color(color)
        } else {
            return nil
        }
    }

    public var rawValue: String {
        switch self {
        case .themesOwn: "theme"
        case .color(let color): color.text
        }
    }
}
