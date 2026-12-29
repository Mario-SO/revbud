import Appearance
import SwiftUI

/// The picture someone has on GitHub, or their first letter until it is there.
public struct Face: View {
    private let name: String
    private let isBot: Bool
    private let picture: URL?
    private let size: CGFloat

    public init(name: String, isBot: Bool, picture: URL?, size: CGFloat) {
        self.name = name
        self.isBot = isBot
        self.picture = picture
        self.size = size
    }

    public var body: some View {
        AsyncImage(url: picture) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Group {
                if isBot { Image(systemName: "gearshape.fill").font(.system(size: size * 0.45)) } else { Text(name.prefix(1).uppercased()) }
            }
            .font(.system(size: size * 0.53, weight: .bold))
            .foregroundStyle(.palette(\.text).opacity(0.75))
            .frame(width: size, height: size)
            .background(.palette(\.text).opacity(0.12), in: .circle)
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}

/// How something stands, in a word that can be told from its colour as well.
public struct StateBadge: View {
    private let words: String
    private let symbol: String
    private let color: KeyPath<Palette, HexColor> & Sendable

    public init(_ words: String, symbol: String, color: KeyPath<Palette, HexColor> & Sendable) {
        self.words = words
        self.symbol = symbol
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 9.5, weight: .bold))
            Text(words)
        }
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(PaletteStyle.palette(color))
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(PaletteStyle.palette(color).opacity(0.13), in: .capsule)
        .fixedSize()
    }
}
