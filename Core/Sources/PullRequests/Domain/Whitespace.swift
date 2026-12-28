extension ChangedFile {
    /// The same file as if spaces and tabs never counted as a change, like `git diff -w`. A file
    /// that changed in nothing else has no hunks left.
    ///
    /// - Parameter kept: Lines that must stay as they are, because a comment quotes them.
    public func ignoringWhitespace(keeping kept: Set<LinePosition> = []) -> ChangedFile {
        guard case .hunks(let hunks) = content else { return self }

        let quiet = hunks.map { hunk in
            let lines = hunk.lines.ignoringWhitespace(keeping: kept)
            return (context: hunk.context, lines: lines ?? hunk.lines, isNear: (lines ?? hunk.lines).isNearAChange(or: kept), isSame: lines == nil)
        }
        // Most files. The very same one is known at a glance not to have changed.
        if !hunks.isEmpty, quiet.allSatisfy({ $0.isSame && !$0.isNear.contains(false) }) { return self }

        var runs = Runs()
        for (hunkContext, lines, isNear, _) in quiet {
            var context = hunkContext

            for (line, isNear) in zip(lines, isNear) where isNear {
                runs.add(line, context: context)
                context = nil
            }
        }
        let left = runs.hunks
        let changed = left.flatMap(\.lines)

        return ChangedFile(
            path: path, previousPath: previousPath, change: change,
            additions: changed.count { $0.kind == .added },
            deletions: changed.count { $0.kind == .removed },
            content: .hunks(left), lineCount: lineCount
        )
    }
}

private extension [DiffLine] {
    /// Nil when that leaves every line as it is.
    func ignoringWhitespace(keeping kept: Set<LinePosition>) -> [DiffLine]? {
        var result: [DiffLine] = []
        var isSame = true
        var rest = self[...]

        while !rest.isEmpty {
            let before = rest.prefix { $0.kind != .removed }
            result += before
            rest = rest[before.endIndex...]

            let removed = rest.prefix { $0.kind == .removed }
            let added = rest[removed.endIndex...].prefix { $0.kind == .added }
            rest = rest[added.endIndex...]

            let isQuoted = !kept.isEmpty && (removed + added).contains { kept.contains($0.id) }
            if !isQuoted, let matching = Self.matching(Array(removed), Array(added)) {
                result += matching
                isSame = false
            } else {
                result += removed
                result += added
            }
        }
        return isSame ? nil : result
    }

    /// Lines that differ in whitespace alone become one unchanged line, with its new text. Nil
    /// when there are none.
    static func matching(_ removed: [DiffLine], _ added: [DiffLine]) -> [DiffLine]? {
        guard !removed.isEmpty, !added.isEmpty else { return nil }
        let (old, new) = (removed.map(\.textWithoutWhitespace), added.map(\.textWithoutWhitespace))
        // Looking for the difference takes long where everything is different, as it mostly is.
        guard !Set(old).isDisjoint(with: new) else { return nil }
        return matching(removed, added, by: new.difference(from: old))
    }

    static func matching(_ removed: [DiffLine], _ added: [DiffLine], by difference: CollectionDifference<String>) -> [DiffLine] {
        var gone = Set<Int>()
        var new = Set<Int>()
        for change in difference {
            switch change {
            case .remove(let offset, _, _): gone.insert(offset)
            case .insert(let offset, _, _): new.insert(offset)
            }
        }

        var result: [DiffLine] = []
        var (i, j) = (0, 0)
        while i < removed.count || j < added.count {
            if i < removed.count, gone.contains(i) {
                result.append(removed[i])
                i += 1
            } else if j < added.count, new.contains(j) {
                result.append(added[j])
                j += 1
            } else {
                result.append(.unchanged(added[j].text, old: removed[i].oldNumber ?? 0, new: added[j].newNumber ?? 0))
                (i, j) = (i + 1, j + 1)
            }
        }
        return result
    }

    /// Whether each line is close enough to something that still counts to be shown.
    func isNearAChange(or kept: Set<LinePosition>) -> [Bool] {
        var isNear = Array<Bool>(repeating: false, count: count)
        for (index, line) in enumerated() where line.kind != .unchanged || kept.contains(line.id) {
            for near in Swift.max(0, index - Hunk.contextLines)...Swift.min(count - 1, index + Hunk.contextLines) {
                isNear[near] = true
            }
        }
        return isNear
    }
}

private extension DiffLine {
    var textWithoutWhitespace: String {
        // Taking a text apart into characters is slow, and code hardly ever needs it.
        guard text.utf8.allSatisfy({ $0 < 0x80 }) else { return text.filter { !$0.isWhitespace } }
        return String(decoding: text.utf8.filter { $0 != 0x20 && !(0x09...0x0D).contains($0) }, as: UTF8.self)
    }
}
