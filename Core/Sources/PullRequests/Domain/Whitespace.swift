extension ChangedFile {
    /// The same file as if spaces and tabs never counted as a change, like `git diff -w`. A file
    /// that changed in nothing else has no hunks left.
    ///
    /// - Parameter kept: Lines that must stay as they are, because a comment quotes them.
    public func ignoringWhitespace(keeping kept: Set<LinePosition> = []) -> ChangedFile {
        guard case .hunks(let hunks) = content else { return self }

        var runs = Runs()
        for hunk in hunks {
            let lines = hunk.lines.ignoringWhitespace(keeping: kept)
            let isNear = lines.isNearAChange(or: kept)
            var context = hunk.context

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
    func ignoringWhitespace(keeping kept: Set<LinePosition>) -> [DiffLine] {
        var result: [DiffLine] = []
        var rest = self[...]

        while !rest.isEmpty {
            result += rest.prefix { $0.kind != .removed }
            rest = rest.drop { $0.kind != .removed }

            let removed = rest.prefix { $0.kind == .removed }
            let added = rest[removed.endIndex...].prefix { $0.kind == .added }
            rest = rest[added.endIndex...]

            let isQuoted = (removed + added).contains { kept.contains($0.id) }
            result += isQuoted ? Array(removed + added) : Self.matching(Array(removed), Array(added))
        }
        return result
    }

    /// Lines that differ in whitespace alone become one unchanged line, with its new text.
    static func matching(_ removed: [DiffLine], _ added: [DiffLine]) -> [DiffLine] {
        let difference = added.map(\.textWithoutWhitespace).difference(from: removed.map(\.textWithoutWhitespace))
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
    var textWithoutWhitespace: String { text.filter { !$0.isWhitespace } }
}
