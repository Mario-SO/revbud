/// Every colour in the app. Swapping the palette restyles the whole window.
///
/// `pen` is non-photo blue, the pencil editors mark proofs with. It appears only on what the
/// reviewer made or is about to do: a selection, a comment number, the main action.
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

    public let pen: HexColor
    public let onPen: HexColor
    public let added: HexColor
    public let removed: HexColor

    /// Roles left out are drawn in `text`.
    public let syntax: [SyntaxRole: HexColor]

    public var id: String { name }

    public func color(for role: SyntaxRole) -> HexColor {
        syntax[role] ?? text
    }
}

/// What a piece of code is, as far as colouring it goes.
public enum SyntaxRole: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case comment, string, number, keyword, `operator`, type, function, macro
    case tag, attribute, property, constant, punctuation
}
