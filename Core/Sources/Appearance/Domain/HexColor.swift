import Foundation

/// A colour written the way palette files write it: `#8BD3F2`.
public struct HexColor: Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init?(_ text: String) {
        guard text.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil, let value = UInt32(text.dropFirst(), radix: 16)
        else { return nil }

        red = Double(value >> 16 & 0xFF) / 255
        green = Double(value >> 8 & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }
}

extension HexColor {
    /// WCAG contrast, from 1 (the same colour) to 21 (black on white).
    public func contrast(with other: HexColor) -> Double {
        let (darker, lighter) = (min(luminance, other.luminance), max(luminance, other.luminance))
        return (lighter + 0.05) / (darker + 0.05)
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
        let channels = [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }
        var container = encoder.singleValueContainer()
        try container.encode("#" + channels.joined())
    }
}
