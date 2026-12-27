import PullRequests

/// Every place the cursor can stop in some files, in the order they are read.
public struct DiffCourse: Sendable {
    /// One row on screen. Split diffs have a line on both sides of some rows.
    fileprivate struct Stop: Sendable {
        let path: String
        let old: LinePosition?
        let new: LinePosition?
        let isChange: Bool

        func position(on side: Motion.Side) -> LinePosition? {
            switch side {
            case .old: old ?? new
            case .new: new ?? old
            }
        }
    }

    private let stops: [Stop]

    /// - Parameter folded: Files drawn as a header alone, where the cursor stops once.
    public init(through files: [ChangedFile], folded: Set<String> = [], isSplit: Bool = false) {
        stops = files.flatMap { file -> [Stop] in
            guard !folded.contains(file.path), !file.hunks.isEmpty else {
                return [Stop(path: file.path, old: nil, new: nil, isChange: false)]
            }
            return file.hunks.flatMap { hunk in
                if isSplit {
                    hunk.pairs.map { pair in
                        Stop(
                            path: file.path, old: pair.old?.id, new: pair.new?.id,
                            isChange: (pair.old ?? pair.new)?.kind != .unchanged
                        )
                    }
                } else {
                    hunk.lines.map { Stop(path: file.path, old: nil, new: $0.id, isChange: $0.kind != .unchanged) }
                }
            }
        }
    }

    public var start: DiffCursor? { stops.first.map { cursor(at: $0, on: .new) } }

    /// Where a motion leads. It goes as far as it can, and returns `nil` when that is nowhere.
    public func destination(of motion: Motion, from cursor: DiffCursor?) -> DiffCursor? {
        guard let cursor, let here = index(of: cursor) else { return start }

        let there: Int? = switch motion {
        case .lines(let count): min(max(here + count, 0), stops.count - 1)
        case .toTop: 0
        case .toBottom: stops.count - 1
        case .toLine(let number): index(ofLine: number, in: cursor.path)
        case .changes(let count): step(count, from: here) { startsChange(at: $0) }
        case .files(let count): step(count, from: here) { startsFile(at: $0) }
        case .toSide: here
        }

        guard let there else { return nil }
        let side = if case .toSide(let side) = motion { side } else { cursor.side }
        let destination = self.cursor(at: stops[there], on: side)
        return destination == cursor ? nil : destination
    }

    /// The closest of some places after the cursor, or before it, going round at the ends.
    public func next(among places: [DiffCursor], from cursor: DiffCursor?, backwards: Bool = false) -> DiffCursor? {
        let indexes = indexes
        let order = places
            .compactMap { place in
                let index = place.position.map { indexes[Line(path: place.path, position: $0)] } ?? index(of: place)
                return index.map { (index: $0, place: place) }
            }
            .sorted { $0.index < $1.index }
        let here = cursor.flatMap(index(of:)) ?? -1

        return backwards
            ? (order.last { $0.index < here } ?? order.last)?.place
            : (order.first { $0.index > here } ?? order.first)?.place
    }

    public func contains(_ cursor: DiffCursor) -> Bool { index(of: cursor) != nil }
}

private extension DiffCourse {
    struct Line: Hashable {
        let path: String
        let position: LinePosition
    }

    /// For looking up many lines at once. There can be thousands of matches in as many lines.
    var indexes: [Line: Int] {
        var indexes: [Line: Int] = [:]
        for (index, stop) in stops.enumerated() {
            if let old = stop.old { indexes[Line(path: stop.path, position: old)] = index }
            if let new = stop.new { indexes[Line(path: stop.path, position: new)] = index }
        }
        return indexes
    }

    func cursor(at stop: Stop, on side: Motion.Side) -> DiffCursor {
        DiffCursor(path: stop.path, position: stop.position(on: side), side: side)
    }

    func index(of cursor: DiffCursor) -> Int? {
        stops.firstIndex {
            $0.path == cursor.path && (cursor.position == nil || $0.old == cursor.position || $0.new == cursor.position)
        }
    }

    /// Counts by the new lines, or by the old ones in a file that has no others.
    func index(ofLine number: Int, in path: String) -> Int? {
        let lines = stops.enumerated().filter { $0.element.path == path }
        let isDeleted = !lines.contains { $0.element.new?.isNew == true }

        return lines.first { line in
            guard let position = line.element.new ?? line.element.old else { return false }
            return position.isNew != isDeleted && position.number >= number
        }?.offset ?? lines.last?.offset
    }

    func startsChange(at index: Int) -> Bool {
        guard stops[index].isChange else { return false }
        return index == 0 || !stops[index - 1].isChange || startsFile(at: index)
    }

    func startsFile(at index: Int) -> Bool {
        index == 0 || stops[index - 1].path != stops[index].path
    }

    /// The nth place that starts something. Going back from the middle of one, its own start is
    /// the first.
    func step(_ count: Int, from index: Int, to starts: (Int) -> Bool) -> Int? {
        let places = count > 0
            ? Array(stops.indices.dropFirst(index + 1).lazy.filter(starts).prefix(count))
            : Array(stops.indices.prefix(index).reversed().lazy.filter(starts).prefix(-count))
        return places.last
    }
}

private extension LinePosition {
    var number: Int { switch self { case .old(let number), .new(let number): number } }
    var isNew: Bool { if case .new = self { true } else { false } }
}
