import PullRequests

/// The lines a comment is about, quoted exactly as they were when it was written.
///
/// The quote travels with the comment, so it survives a force push, a deleted branch and
/// being offline.
public struct Passage: Hashable, Codable, Sendable {
    public let path: String
    public let lines: [DiffLine]

    fileprivate init(path: String, lines: [DiffLine]) {
        self.path = path
        self.lines = lines
    }
}

extension Passage {
    /// Selects from one line to another, in either direction. A passage never leaves the hunk
    /// it starts in, because the lines between two hunks are not on screen.
    public init?(in file: ChangedFile, from start: LinePosition, to end: LinePosition) {
        guard
            let hunk = file.hunks.first(where: { $0.lines.contains { $0.id == start } }),
            let first = hunk.lines.firstIndex(where: { $0.id == start })
        else { return nil }

        let last = hunk.lines.firstIndex { $0.id == end }
            ?? file.edge(of: hunk, towards: end)

        self.init(path: file.path, lines: Array(hunk.lines[min(first, last)...max(first, last)]))
    }

    public func contains(_ position: LinePosition) -> Bool {
        lines.contains { $0.id == position }
    }

    /// The line a comment is shown under.
    public var lastPosition: LinePosition { lines[lines.count - 1].id }

    /// New-side line numbers, unless only removed lines were selected.
    public var newNumbers: ClosedRange<Int>? { Self.range(of: lines.compactMap(\.newNumber)) }

    public var removedNumbers: ClosedRange<Int>? {
        Self.range(of: lines.filter { $0.kind == .removed }.compactMap(\.oldNumber))
    }

    private static func range(of numbers: [Int]) -> ClosedRange<Int>? {
        guard let first = numbers.first, let last = numbers.last else { return nil }
        return first...last
    }
}

extension Passage {
    /// Finds the same code in a newer version of the file, wherever it has moved to.
    /// When it appears more than once, the copy closest to the original wins.
    func relocated(in file: ChangedFile) -> Passage? {
        let survivors = lines.filter { $0.kind != .removed }
        let quote = survivors.isEmpty ? lines : survivors
        let isGone: (DiffLine) -> Bool = { $0.kind == .removed }

        let candidates = file.hunks.flatMap { hunk in
            let side = hunk.lines.filter { isGone($0) == survivors.isEmpty }

            return side.indices
                .prefix(max(0, side.count - quote.count + 1))
                .map { side[$0..<($0 + quote.count)] }
                .filter { $0.map(\.text) == quote.map(\.text) }
        }

        return candidates
            .min { distance(to: $0) < distance(to: $1) }
            .map { Passage(path: file.path, lines: Array($0)) }
    }

    private func distance(to candidate: ArraySlice<DiffLine>) -> Int {
        abs((candidate.first?.number ?? 0) - (lines.first?.number ?? 0))
    }
}

private extension DiffLine {
    var number: Int { newNumber ?? oldNumber ?? 0 }
}

private extension ChangedFile {
    /// Where to stop when a selection is dragged out of `hunk`: its last line when dragging
    /// down, its first when dragging up.
    func edge(of hunk: Hunk, towards position: LinePosition) -> Int {
        let start = hunks.firstIndex(of: hunk) ?? 0
        let isBelow = hunks[start...].dropFirst().contains { $0.lines.contains { $0.id == position } }
        return isBelow ? hunk.lines.count - 1 : 0
    }
}
