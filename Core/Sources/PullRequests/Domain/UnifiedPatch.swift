/// Reads the patch GitHub sends for a file.
///
/// GitHub's own patch is used, never a recomputed diff, so line numbers always match the ones
/// on github.com. A patch that does not add up is rejected as a whole instead of being shown
/// with lines missing.
public enum UnifiedPatch {
    public static func hunks(in patch: String) -> [Hunk]? {
        var lines = DiffLines(of: patch.utf8[...])

        guard let hunks = readHunks(from: &lines), !hunks.isEmpty, lines.isEmpty else { return nil }
        return hunks
    }

    /// Splits at "\n" alone. Swift would take "\r\n" for one character and find no line in it.
    static func lines(of text: String) -> ArraySlice<String> {
        text.utf8
            .split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            .map { String(Substring($0)) }[...]
    }

    /// Takes hunks for as long as there are any, or returns `nil` if one does not add up.
    static func readHunks(from lines: inout DiffLines) -> [Hunk]? {
        var hunks: [Hunk] = []

        while let header = lines.first.flatMap(Header.init) {
            lines.removeFirst()
            guard let hunk = header.readHunk(from: &lines) else { return nil }
            hunks.append(hunk)
        }

        return hunks
    }
}

/// `@@ -40,23 +40,27 @@ impl Worker`
private struct Header {
    let oldStart: Int
    let oldCount: Int
    let newStart: Int
    let newCount: Int
    let context: String?

    init?(_ line: DiffLines.Line) {
        guard
            var rest = line.dropping("@@ -"),
            let old = Self.readRange(from: &rest),
            var rest = rest.dropping(" +"),
            let new = Self.readRange(from: &rest),
            let context = rest.dropping(" @@")?.text.drop(while: \.isWhitespace)
        else { return nil }

        (oldStart, oldCount) = old
        (newStart, newCount) = new
        self.context = context.isEmpty ? nil : String(context)
    }

    /// `40,23`, or `40` alone for one line.
    private static func readRange(from text: inout DiffLines.Line) -> (start: Int, count: Int)? {
        guard let start = readNumber(from: &text) else { return nil }
        guard let rest = text.dropping(",") else { return (start, 1) }

        text = rest
        return readNumber(from: &text).map { (start, $0) }
    }

    /// No file has a line with more digits than this, and adding two such numbers can't overflow.
    private static func readNumber(from text: inout DiffLines.Line) -> Int? {
        let digits = text.prefix { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }
        guard !digits.isEmpty, digits.count <= 18 else { return nil }

        text = text[digits.endIndex...]
        return digits.reduce(0) { $0 * 10 + Int($1 - UInt8(ascii: "0")) }
    }

    /// Takes as many lines as the header promised, or returns `nil` if they are not there.
    func readHunk(from lines: inout DiffLines) -> Hunk? {
        var old = oldStart
        var new = newStart
        var read: [DiffLine] = []

        while old < oldStart + oldCount || new < newStart + newCount {
            guard let line = lines.popFirst(), let sign = line.first else { return nil }

            switch sign {
            case UInt8(ascii: " "):
                read.append(.unchanged(line.dropFirst().text, old: old, new: new))
                old += 1
                new += 1
            case UInt8(ascii: "+"):
                read.append(.added(line.dropFirst().text, new: new))
                new += 1
            case UInt8(ascii: "-"):
                read.append(.removed(line.dropFirst().text, old: old))
                old += 1
            case UInt8(ascii: "\\"):
                continue
            default:
                return nil
            }
        }

        // "\ No newline at end of file" belongs to the line above it.
        if lines.first?.first == UInt8(ascii: "\\") { lines.removeFirst() }

        guard old == oldStart + oldCount, new == newStart + newCount else { return nil }

        return Hunk(context: context, lines: read)
    }
}

/// The lines of a diff that are still to be read, as UTF-8.
///
/// A diff can have tens of thousands of them. In bytes a line is found and told apart without
/// making a `String` of it, which only the lines that are kept need. It ends at "\n" alone, so
/// "\r" stays part of its line.
struct DiffLines {
    typealias Line = ArraySlice<UInt8>

    private(set) var first: Line?
    private var rest: Line

    /// Text without any "\n" is one line, even when it is empty.
    init(of text: Substring.UTF8View) {
        rest = Array(text)[...]
        first = nil
        first = nextLine()
    }

    var isEmpty: Bool { first == nil }

    mutating func popFirst() -> Line? {
        defer { removeFirst() }
        return first
    }

    /// The text after the last "\n" is a line too, but there is none after that.
    mutating func removeFirst() {
        first = first?.endIndex == rest.endIndex ? nil : nextLine()
    }

    private mutating func nextLine() -> Line {
        let end = rest.firstIndex(of: UInt8(ascii: "\n"))
        let line = rest[..<(end ?? rest.endIndex)]
        rest = rest[(end.map { $0 + 1 } ?? rest.endIndex)...]
        return line
    }
}

extension DiffLines.Line {
    var text: String { String(decoding: self, as: UTF8.self) }

    /// The rest of the line, or `nil` if it does not start this way.
    func dropping(_ prefix: StaticString) -> DiffLines.Line? {
        let prefix = UnsafeBufferPointer(start: prefix.utf8Start, count: prefix.utf8CodeUnitCount)
        return starts(with: prefix) ? dropFirst(prefix.count) : nil
    }
}
