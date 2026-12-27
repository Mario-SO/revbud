import PullRequests

/// Whatever works out what each piece of code is. It says nothing about colour: that is the
/// palette's job, so changing palettes never means reading the code again.
public protocol SyntaxHighlighter: Sendable {
    func highlight(_ file: ChangedFile) async -> SyntaxHighlights
}

/// The roles found in one file. Lines with nothing found are drawn plain.
public struct SyntaxHighlights: Hashable, Sendable {
    public struct Span: Hashable, Sendable {
        /// Counted in UTF-16 units from the start of the line.
        public let range: Range<Int>
        public let role: SyntaxRole

        public init(_ range: Range<Int>, _ role: SyntaxRole) {
            self.range = range
            self.role = role
        }
    }

    public static let none = SyntaxHighlights([:])

    private let spans: [LinePosition: [Span]]

    public init(_ spans: [LinePosition: [Span]]) {
        self.spans = spans
    }

    /// The spans of a line, in order and never overlapping.
    public subscript(position: LinePosition) -> [Span] { spans[position] ?? [] }
}
