/// Reads a whole diff, as `git diff` writes it, into the files it changes.
///
/// It gives up on anything it does not fully understand. Whoever asked can then get the files
/// another way, which beats showing a diff with something missing.
public enum UnifiedDiff {
    public static func files(in diff: String) -> [ChangedFile]? {
        guard !diff.isEmpty else { return [] }
        let endsWithNewline = diff.utf8.last == UInt8(ascii: "\n")
        var lines = DiffLines(of: endsWithNewline ? diff.utf8.dropLast() : diff.utf8[...])

        var files: [ChangedFile] = []
        while !lines.isEmpty {
            guard let file = FileHeader(from: &lines)?.readFile(from: &lines) else { return nil }
            files.append(file)
        }
        return files
    }
}

/// Everything between `diff --git a/old.rs b/new.rs` and the first hunk.
private struct FileHeader {
    private var path: String?
    private var previousPath: String?
    private var change = ChangedFile.Change.modified

    init?(from lines: inout DiffLines) {
        guard let names = lines.popFirst()?.dropping("diff --git ") else { return nil }

        // Git leaves these out when only the mode changed, or the file is empty or binary.
        path = Self.nameOnBothSides(of: names)

        while let line = lines.first, line.dropping("@@ ") == nil, line.dropping("diff --git ") == nil {
            lines.removeFirst()
            guard read(line) else { return nil }
        }
    }

    func readFile(from lines: inout DiffLines) -> ChangedFile? {
        guard let path, let hunks = UnifiedPatch.readHunks(from: &lines) else { return nil }
        func count(_ kind: DiffLine.Kind) -> Int {
            hunks.reduce(0) { $0 + $1.lines.count { $0.kind == kind } }
        }

        return ChangedFile(
            path: path,
            previousPath: previousPath,
            change: change,
            additions: count(.added),
            deletions: count(.removed),
            content: hunks.isEmpty ? .unavailable : .hunks(hunks)
        )
    }

    /// Returns `false` for a line that has no meaning here.
    private mutating func read(_ line: DiffLines.Line) -> Bool {
        if line.dropping("new file mode ") != nil {
            change = .added
        } else if line.dropping("deleted file mode ") != nil {
            change = .removed
        } else if let name = line.dropping("rename from ") {
            change = .renamed
            previousPath = name.text
        } else if let name = line.dropping("rename to ") ?? line.dropping("+++ b/") ?? line.dropping("--- a/") {
            // Git ends a name that has spaces in it with a tab.
            path = (name.last == UInt8(ascii: "\t") ? name.dropLast() : name).text
        } else {
            return Self.saysNothingNew.contains { line.dropping($0) != nil }
        }
        return true
    }

    private static let saysNothingNew: [StaticString] = [
        "index ", "old mode ", "new mode ", "similarity index ", "dissimilarity index ",
        "--- /dev/null", "+++ /dev/null", "Binary files ",
    ]

    /// "a/x.rs b/x.rs" holds the same name twice, so it can be cut in the middle even when the
    /// name has spaces.
    private static func nameOnBothSides(of names: DiffLines.Line) -> String? {
        let middle = names.startIndex + names.count / 2

        guard
            let old = names[..<middle].dropping("a/"),
            let new = names[middle...].dropping(" b/"),
            old == new
        else { return nil }
        return new.text
    }
}
