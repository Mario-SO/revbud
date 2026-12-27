/// Reads the patch GitHub sends for a file.
///
/// GitHub's own patch is used, never a recomputed diff, so line numbers always match the ones
/// on github.com. A patch that does not add up is rejected as a whole instead of being shown
/// with lines missing.
public enum UnifiedPatch {
    public static func hunks(in patch: String) -> [Hunk]? {
        var lines = lines(of: patch)

        guard let hunks = readHunks(from: &lines), !hunks.isEmpty, lines.isEmpty else { return nil }
        return hunks
    }

    /// Splits at "\n" alone. Swift would take "\r\n" for one character and find no line in it.
    static func lines(of text: String) -> ArraySlice<String> {
        text.unicodeScalars
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0) }[...]
    }

    /// Takes hunks for as long as there are any, or returns `nil` if one does not add up.
    static func readHunks(from lines: inout ArraySlice<String>) -> [Hunk]? {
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

    init?(_ text: String) {
        guard
            let match = text.prefixMatch(of: /@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/),
            let oldStart = Int(match.1), let oldCount = Int(match.2 ?? "1"),
            let newStart = Int(match.3), let newCount = Int(match.4 ?? "1")
        else { return nil }

        let context = text[match.range.upperBound...].drop(while: \.isWhitespace)

        self.oldStart = oldStart
        self.oldCount = oldCount
        self.newStart = newStart
        self.newCount = newCount
        self.context = context.isEmpty ? nil : String(context)
    }

    /// Takes as many lines as the header promised, or returns `nil` if they are not there.
    func readHunk(from lines: inout ArraySlice<String>) -> Hunk? {
        var old = oldStart
        var new = newStart
        var read: [DiffLine] = []

        while old < oldStart + oldCount || new < newStart + newCount {
            guard let line = lines.popFirst() else { return nil }
            let text = String(line.unicodeScalars.dropFirst())

            switch line.unicodeScalars.first {
            case " ":
                read.append(.unchanged(text, old: old, new: new))
                old += 1
                new += 1
            case "+":
                read.append(.added(text, new: new))
                new += 1
            case "-":
                read.append(.removed(text, old: old))
                old += 1
            case "\\":
                continue
            default:
                return nil
            }
        }

        // "\ No newline at end of file" belongs to the line above it.
        if lines.first?.hasPrefix("\\") == true { lines.removeFirst() }

        guard old == oldStart + oldCount, new == newStart + newCount else { return nil }

        return Hunk(context: context, lines: read)
    }
}
