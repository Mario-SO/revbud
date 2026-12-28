import PullRequests

/// What a file's changes are in: its functions and types, as far as the diff shows them.
public struct Outline: Hashable, Sendable {
    public struct Entry: Hashable, Sendable, Identifiable {
        /// The name of the function or type, or where the lines are when nothing says it.
        public let title: String
        /// Whether `title` is a name out of the code.
        public let isNamed: Bool
        public let lines: [DiffLine]

        public var start: LinePosition { lines[0].id }
        public var id: LinePosition { start }
        public var additions: Int { lines.count { $0.kind == .added } }
        public var deletions: Int { lines.count { $0.kind == .removed } }

        public func contains(_ position: LinePosition) -> Bool { lines.contains { $0.id == position } }
    }

    public let entries: [Entry]

    public init(of file: ChangedFile) {
        entries = file.hunks.flatMap(Self.entries)
    }

    public func entry(at position: LinePosition) -> Entry? { entries.first { $0.contains(position) } }

    /// Cuts a hunk where something new is declared. A part without changes goes with the next one, or
    /// a hunk would start with the tail of a function nobody touched.
    private static func entries(of hunk: Hunk) -> [Entry] {
        var parts: [(name: String?, lines: [DiffLine])] = [(hunk.context.flatMap(Declaration.name), [])]
        var depth: Int?

        for line in hunk.lines {
            if let declared = Declaration(line.text), declared.indent <= depth ?? .max {
                depth = declared.indent
                parts.append((declared.name, []))
            }
            parts[parts.count - 1].lines.append(line)
        }

        var entries: [Entry] = []
        var waiting: [DiffLine] = []
        for part in parts where !part.lines.isEmpty {
            guard part.lines.contains(where: { $0.kind != .unchanged }) else {
                waiting += part.lines
                continue
            }
            // Removed and added as one: the signature was edited.
            if let last = entries.last, last.isNamed, last.title == part.name, waiting.isEmpty {
                entries[entries.count - 1] = Entry(title: last.title, isNamed: true, lines: last.lines + part.lines)
            } else {
                let lines = waiting + part.lines
                entries.append(Entry(title: part.name ?? lines.place, isNamed: part.name != nil, lines: lines))
            }
            waiting = []
        }
        if !waiting.isEmpty {
            if let last = entries.popLast() {
                entries.append(Entry(title: last.title, isNamed: last.isNamed, lines: last.lines + waiting))
            } else {
                entries.append(Entry(title: waiting.place, isNamed: false, lines: waiting))
            }
        }
        return entries
    }
}

private extension [DiffLine] {
    var place: String {
        let numbers = compactMap { $0.newNumber ?? $0.oldNumber }
        guard let first = numbers.first, let last = numbers.last else { return "" }
        return first == last ? "Line \(first)" : "Lines \(Swift.min(first, last))–\(Swift.max(first, last))"
    }
}

/// A line that gives something a name. It knows no language: it looks for the words and the
/// brackets that most of them share.
struct Declaration {
    let name: String
    let indent: Int

    init?(_ line: String) {
        let indent = line.prefix { $0 == " " || $0 == "\t" }.count
        let code = line.dropFirst(indent)
        guard indent <= 8, let name = Self.name(of: code) else { return nil }
        self.name = name
        self.indent = indent
    }

    /// Git gives the start of a line as the context of a hunk.
    static func name(in context: String) -> String? { name(of: context.drop(while: \.isWhitespace)) }

    /// Most lines declare nothing, and there are thousands. So the patterns only see the few that
    /// have the right words.
    private static func name(of code: Substring) -> String? {
        guard let first = code.first, first.isLetter || first == "_" || first == "@" || first == "#", code.utf8.count < 200 else { return nil }
        let words = code.prefix(120).split(maxSplits: 7) { !$0.isLetter && $0 != "_" }

        // `test("tries again", …)` goes by what it tests.
        if let word = words.first, tests.contains(word), let match = try? testPattern.prefixMatch(in: code) { return String(match.1) }
        // `func (s *Store) Find(` has who it is for before its name.
        if words.contains(where: keywords.contains), let match = try? keywordPattern.prefixMatch(in: code) { return String(match.1) }
        // `const send = async (job) => {`
        if words.contains(where: variables.contains), code.contains("=>") || code.contains("function"),
           let match = try? variablePattern.prefixMatch(in: code) { return String(match.1) }
        // `async markWaiting(id: string) {`, and the same in Java and C.
        if code.last(where: { !$0.isWhitespace }) == "{", let word = words.first, !notNames.contains(word),
           let match = try? methodPattern.prefixMatch(in: code), !notNames.contains(match.1) { return String(match.1) }
        return nil
    }

    // They never change, and a `Regex` can't say so itself.
    private nonisolated(unsafe) static let testPattern = /(?:test|it|describe|context)(?:\.\w+)?\(\s*["'`]([^"'`]+)["'`]/
    private nonisolated(unsafe) static let keywordPattern =
        /(?:[\w@.()]+\s+){0,5}?(?:func|function\*?|fn|def|class|struct|enum|interface|protocol|extension|trait|impl|module|namespace|object|record)\s+(?:\([^)]*\)\s*)?(?:<[^>]*>\s*)?([\w$.]+)/
    private nonisolated(unsafe) static let variablePattern =
        /(?:export\s+)?(?:default\s+)?(?:const|let|var|val)\s+([\w$]+)\s*(?::[^=]+)?=\s*(?:async\s*)?(?:function|\([^)]*\)[^=]*=>|\w+\s*=>)/
    private nonisolated(unsafe) static let methodPattern = /(?:[\w<>\[\],*&:?.]+\s+){0,6}?([\w$~]+)\s*\([^;]*\{\s*$/

    private static let tests: Set<Substring> = ["test", "it", "describe", "context"]
    private static let keywords: Set<Substring> = [
        "func", "function", "fn", "def", "class", "struct", "enum", "interface", "protocol", "extension", "trait", "impl", "module",
        "namespace", "object", "record",
    ]
    private static let variables: Set<Substring> = ["const", "let", "var", "val"]
    private static let notNames: Set<Substring> = [
        "if", "for", "while", "switch", "catch", "return", "else", "do", "guard", "with", "match", "await", "throw", "new", "case",
        "using", "lock", "synchronized", "foreach", "until", "unless", "elif",
    ]
}
