/// A run of neighbouring lines in a diff.
public struct Hunk: Hashable, Codable, Sendable {
    /// The function or type the hunk sits in, when Git could tell.
    public let context: String?
    public let lines: [DiffLine]

    public init(context: String? = nil, lines: [DiffLine]) {
        self.context = context
        self.lines = lines
    }
}

/// One line of a diff, numbered the way GitHub numbers it.
public struct DiffLine: Hashable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case unchanged, added, removed
    }

    public let kind: Kind
    public let text: String
    public let oldNumber: Int?
    public let newNumber: Int?

    private init(_ kind: Kind, _ text: String, old: Int?, new: Int?) {
        self.kind = kind
        self.text = text
        self.oldNumber = old
        self.newNumber = new
    }

    public static func unchanged(_ text: String, old: Int, new: Int) -> DiffLine {
        DiffLine(.unchanged, text, old: old, new: new)
    }

    public static func added(_ text: String, new: Int) -> DiffLine {
        DiffLine(.added, text, old: nil, new: new)
    }

    public static func removed(_ text: String, old: Int) -> DiffLine {
        DiffLine(.removed, text, old: old, new: nil)
    }

    public var id: LinePosition {
        newNumber.map(LinePosition.new) ?? .old(oldNumber ?? 0)
    }
}

/// Where a line is: its number, on the side of the diff where that number means something.
/// A removed line only exists on the old side. Every other line is named by its new number.
public enum LinePosition: Hashable, Codable, Sendable {
    case old(Int)
    case new(Int)
}
