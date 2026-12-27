/// Every colour in the app. Swapping the palette restyles the whole window.
///
/// `pen` is what the reviewer marks with: a highlighter's amber in Graphite, revbud's own
/// palette, and the best-known accent of every other theme. It appears only on what the reviewer made or is
/// about to do: a selection, a comment number, the main action. That is why it must not look
/// like `added` or `removed`, which are the author's.
public struct Palette: Hashable, Codable, Sendable, Identifiable {
    public let name: String
    public let isDark: Bool

    /// The window itself, around the panes that float on it.
    public let surface: HexColor
    /// Behind code.
    public let background: HexColor
    /// What is lifted off either: a comment, a field, a selected row.
    public let raised: HexColor
    public let text: HexColor
    public let secondaryText: HexColor

    public private(set) var pen: HexColor
    public private(set) var onPen: HexColor
    public let added: HexColor
    public let removed: HexColor

    /// Roles left out are drawn in `text`.
    public let syntax: [SyntaxRole: HexColor]

    public var id: String { name }

    public func color(for role: SyntaxRole) -> HexColor {
        syntax[role] ?? text
    }
}

extension Palette {
    /// The palette with another pen. The colour is made lighter on a dark palette, or darker on
    /// a light one, until a thin line of it can be seen, so any colour works with any palette.
    public func withPen(_ color: HexColor) -> Palette {
        let visible = stride(from: 0, through: 1, by: 0.02).lazy
            .map { isDark ? color.lightened(by: $0) : color.darkened(by: $0) }
            .first { $0.contrast(with: background) >= 3 && $0.contrast(with: surface) >= 3 }

        var palette = self
        palette.pen = visible ?? text
        palette.onPen = palette.pen.readableText
        return palette
    }
}

private extension HexColor {
    /// What to write on this colour with: white, or a shade of the colour that is nearly black.
    /// One of white and black always has enough contrast.
    var readableText: HexColor {
        [.white, darkened(by: 0.85)].first { $0.contrast(with: self) >= 4.5 } ?? .black
    }
}

/// What a piece of code is, as far as colouring it goes.
public enum SyntaxRole: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case comment, string, number, keyword, `operator`, type, function, macro
    case tag, attribute, property, constant, punctuation
}
