/// Reads a whole diff, as `git diff` writes it, into the files it changes.
///
/// It gives up on anything it does not fully understand. Whoever asked can then get the files
/// another way, which beats showing a diff with something missing.
public enum UnifiedDiff {
    public static func files(in diff: String) -> [ChangedFile]? {
        var lines = UnifiedPatch.lines(of: diff)
        if lines.last == "" { lines.removeLast() }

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

    init?(from lines: inout ArraySlice<String>) {
        guard let names = lines.popFirst()?.dropping("diff --git ") else { return nil }

        // Git leaves these out when only the mode changed, or the file is empty or binary.
        path = Self.nameOnBothSides(of: names)

        while let line = lines.first, !line.hasPrefix("@@ "), !line.hasPrefix("diff --git ") {
            lines.removeFirst()
            guard read(line) else { return nil }
        }
    }

    func readFile(from lines: inout ArraySlice<String>) -> ChangedFile? {
        guard let path, let hunks = UnifiedPatch.readHunks(from: &lines) else { return nil }
        let changed = hunks.flatMap(\.lines)

        return ChangedFile(
            path: path,
            previousPath: previousPath,
            change: change,
            additions: changed.count { $0.kind == .added },
            deletions: changed.count { $0.kind == .removed },
            content: hunks.isEmpty ? .unavailable : .hunks(hunks)
        )
    }

    /// Returns `false` for a line that has no meaning here.
    private mutating func read(_ line: String) -> Bool {
        if line.hasPrefix("new file mode ") {
            change = .added
        } else if line.hasPrefix("deleted file mode ") {
            change = .removed
        } else if let name = line.dropping("rename from ") {
            change = .renamed
            previousPath = name
        } else if let name = line.dropping("rename to ") ?? line.dropping("+++ b/") ?? line.dropping("--- a/") {
            // Git ends a name that has spaces in it with a tab.
            path = name.hasSuffix("\t") ? String(name.dropLast()) : name
        } else {
            return Self.saysNothingNew.contains { line.hasPrefix($0) }
        }
        return true
    }

    private static let saysNothingNew = [
        "index ", "old mode ", "new mode ", "similarity index ", "dissimilarity index ",
        "--- /dev/null", "+++ /dev/null", "Binary files ",
    ]

    /// "a/x.rs b/x.rs" holds the same name twice, so it can be cut in the middle even when the
    /// name has spaces.
    private static func nameOnBothSides(of names: String) -> String? {
        let middle = names.index(names.startIndex, offsetBy: names.count / 2)

        guard
            let old = String(names[..<middle]).dropping("a/"),
            let new = String(names[middle...]).dropping(" b/"),
            old == new
        else { return nil }
        return new
    }
}

private extension String {
    /// The rest of the text, or `nil` if it does not start this way.
    func dropping(_ prefix: String) -> String? {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
    }
}
