import Foundation

/// A colour written the way palette files write it: `#8BD3F2`.
public struct HexColor: Hashable, Sendable {
    public static let white = HexColor(red: 1, green: 1, blue: 1)
    public static let black = HexColor(red: 0, green: 0, blue: 0)

    public let red: Double
    public let green: Double
    public let blue: Double

    /// Rounds to the 256 steps the written form has, so a colour equals itself after being
    /// saved and read again.
    public init(red: Double, green: Double, blue: Double) {
        func stepped(_ channel: Double) -> Double { (min(max(channel, 0), 1) * 255).rounded() / 255 }

        self.red = stepped(red)
        self.green = stepped(green)
        self.blue = stepped(blue)
    }

    public init?(_ text: String) {
        guard text.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil, let value = UInt32(text.dropFirst(), radix: 16)
        else { return nil }

        red = Double(value >> 16 & 0xFF) / 255
        green = Double(value >> 8 & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }

    public var text: String {
        "#" + [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }
}

extension HexColor {
    /// WCAG contrast, from 1 (the same colour) to 21 (black on white).
    public func contrast(with other: HexColor) -> Double {
        let (darker, lighter) = (min(luminance, other.luminance), max(luminance, other.luminance))
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Moves towards white, keeping the hue and how vivid the colour is.
    /// - Parameter amount: From 0 (as it is) to 1 (white).
    public func lightened(by amount: Double) -> HexColor {
        withLightness(lightness + (1 - lightness) * amount)
    }

    /// - Parameter amount: From 0 (as it is) to 1 (black).
    public func darkened(by amount: Double) -> HexColor {
        withLightness(lightness * (1 - amount))
    }

    /// Lightness as HSL has it. Mixing with black instead would turn amber into mud.
    private var lightness: Double {
        (max(red, green, blue) + min(red, green, blue)) / 2
    }

    private func withLightness(_ new: Double) -> HexColor {
        /// How far the channels may spread from the middle at this lightness.
        func room(_ lightness: Double) -> Double { min(lightness, 1 - lightness) }

        let spread = room(lightness) > 0 ? room(new) / room(lightness) : 0
        func move(_ channel: Double) -> Double { new + (channel - lightness) * spread }
        return HexColor(red: move(red), green: move(green), blue: move(blue))
    }

    private var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

extension HexColor: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)

        guard let color = HexColor(text) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "“\(text)” is not a colour. Write it as #RRGGBB."
            )
        }
        self = color
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
