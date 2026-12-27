/// One row of a split diff: what was there on the left, what is there now on the right.
public struct LinePair: Hashable, Sendable {
    public let old: DiffLine?
    public let new: DiffLine?

    fileprivate init(old: DiffLine?, new: DiffLine?) {
        self.old = old
        self.new = new
    }
}

extension Hunk {
    /// The lines side by side. Removed lines sit beside the added lines that follow them, and
    /// the longer side goes on alone.
    public var pairs: [LinePair] {
        var pairs: [LinePair] = []
        var removed: ArraySlice<DiffLine> = []

        func flush() {
            pairs += removed.map { LinePair(old: $0, new: nil) }
            removed = []
        }

        var isAfterAdded = false
        for line in lines {
            switch line.kind {
            case .unchanged:
                flush()
                pairs.append(LinePair(old: line, new: line))
            case .removed:
                if isAfterAdded { flush() }
                removed.append(line)
            case .added:
                pairs.append(LinePair(old: removed.popFirst(), new: line))
            }
            isAfterAdded = line.kind == .added
        }
        flush()
        return pairs
    }
}
