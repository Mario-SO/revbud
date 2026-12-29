/// A diff leaves out most of a file. These find what it left out, and put it back.

extension ChangedFile {
    package var canShowWholeFile: Bool {
        change != .removed && (content != .unavailable || (change == .renamed && additions + deletions == 0))
    }

    /// The unchanged lines that the diff left out, or `nil` when it doesn't belong to this text.
    public func linesLeftOut(of text: String) -> [DiffLine]? {
        guard canShowWholeFile else { return nil }

        var lines = Array(UnifiedPatch.lines(of: text))
        if lines.last == "" { lines.removeLast() }

        var leftOut: [DiffLine] = []
        var (old, new) = (1, 1)

        func leaveOut(before end: Int) -> Bool {
            guard end >= new, end <= lines.count + 1 else { return false }
            for number in new..<end { leftOut.append(.unchanged(lines[number - 1], old: old + number - new, new: number)) }
            (old, new) = (old + end - new, end)
            return true
        }

        for hunk in hunks {
            let start = hunk.lines.lazy.compactMap(\.newNumber).first ?? new
            guard leaveOut(before: start) else { return nil }
            if let first = hunk.lines.lazy.compactMap(\.oldNumber).first, first != old { return nil }

            for line in hunk.lines {
                if line.oldNumber != nil { old += 1 }
                guard let number = line.newNumber else { continue }
                guard number == new, number <= lines.count, lines[number - 1] == line.text else { return nil }
                new += 1
            }
        }
        return leaveOut(before: lines.count + 1) ? leftOut : nil
    }

    /// The same change with every line of the file.
    public func showingEverything(_ leftOut: [DiffLine]) -> ChangedFile {
        let known = hunks.reduce(0) { $0 + $1.lines.count { $0.newNumber != nil } }
        return showing(leftOut, lineCount: known + leftOut.count)
    }

    /// The same change with more of its unchanged lines around it. Hunks that meet become one.
    public func showing(_ more: [DiffLine], lineCount: Int? = nil) -> ChangedFile {
        guard !more.isEmpty || lineCount != self.lineCount else { return self }
        let shown = Set(hunks.lazy.flatMap(\.lines).compactMap(\.newNumber))
        var more = more
            .filter { $0.kind == .unchanged && !shown.contains($0.newNumber ?? 0) }
            .sorted { ($0.newNumber ?? 0) < ($1.newNumber ?? 0) }[...]
        guard !more.isEmpty || lineCount != self.lineCount else { return self }

        var runs = Runs()
        for hunk in hunks {
            let start = hunk.lines.first
            while let line = more.first, line.isBefore(start) { runs.add(more.removeFirst()) }
            for (index, line) in hunk.lines.enumerated() { runs.add(line, context: index == 0 ? hunk.context : nil) }
        }
        more.forEach { runs.add($0) }

        let hunks = runs.hunks
        return ChangedFile(
            path: path, previousPath: previousPath, change: change, additions: additions, deletions: deletions,
            content: hunks.isEmpty ? content : .hunks(hunks), lineCount: lineCount ?? self.lineCount
        )
    }
}

/// Lines between two hunks, or before the first or after the last, that aren't shown.
public struct Gap: Hashable, Sendable {
    /// The first one, by its number in the file as it is now.
    public let start: Int
    /// Nil after the last hunk of a file whose length isn't known.
    public let count: Int?
    /// The function or type that goes on after it.
    public let context: String?

    public init(start: Int, count: Int?, context: String? = nil) {
        self.start = start
        self.count = count
        self.context = context
    }
}

extension ChangedFile {
    /// What is left out before each hunk, and at last what is left out after them all.
    public var gaps: [Gap?] {
        // Nothing is left out of a file that is all new or all gone.
        guard change == .modified || change == .renamed, !hunks.isEmpty else { return Array(repeating: nil, count: hunks.count + 1) }
        var (old, new) = (1, 1)

        let between = hunks.map { hunk -> Gap? in
            let oldStart = hunk.lines.lazy.compactMap(\.oldNumber).first
            let newStart = hunk.lines.lazy.compactMap(\.newNumber).first
            let count = newStart.map { $0 - new } ?? oldStart.map { $0 - old } ?? 0
            let gap = count > 0 ? Gap(start: new, count: count, context: hunk.context) : nil

            old += count + hunk.lines.count { $0.oldNumber != nil }
            new += count + hunk.lines.count { $0.newNumber != nil }
            return gap
        }
        return between + [gap(after: new - 1)]
    }

    private func gap(after last: Int) -> Gap? {
        if let lineCount { return lineCount > last ? Gap(start: last + 1, count: lineCount - last) : nil }
        // Git shows three lines after a change, and fewer only where the file ends.
        let trailing = hunks.last?.lines.reversed().prefix { $0.kind == .unchanged }.count ?? 0
        return trailing >= Hunk.contextLines ? Gap(start: last + 1, count: nil) : nil
    }
}

extension Hunk {
    /// How many unchanged lines Git shows on each side of a change.
    static let contextLines = 3
}

/// Puts lines into hunks: each goes on as long as no line is missing.
struct Runs {
    private var runs: [(context: String?, lines: [DiffLine])] = []
    private var last: (old: Int?, new: Int?) = (nil, nil)

    var hunks: [Hunk] { runs.map(Hunk.init) }

    mutating func add(_ line: DiffLine, context: String? = nil) {
        let isNext = !runs.isEmpty && follows(line.oldNumber, last.old) && follows(line.newNumber, last.new)
        last = (line.oldNumber ?? last.old, line.newNumber ?? last.new)

        if isNext { runs[runs.count - 1].lines.append(line) } else { runs.append((context, [line])) }
    }

    private func follows(_ number: Int?, _ last: Int?) -> Bool {
        guard let number, let last else { return true }
        return number == last + 1
    }
}

private extension DiffLine {
    /// Only for an unchanged line, which has both numbers.
    func isBefore(_ line: DiffLine?) -> Bool {
        guard let line else { return true }
        if let old = line.oldNumber, let mine = oldNumber { return mine < old }
        return (newNumber ?? 0) < (line.newNumber ?? 0)
    }
}
