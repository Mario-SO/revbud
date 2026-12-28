import PullRequests

/// Every place the cursor can stop in some files, in the order they are read.
public struct DiffCourse: Sendable {
    /// One row on screen. Split diffs have a line on both sides of some rows.
    fileprivate struct Stop: Sendable {
        /// The place of its file. Without the path itself, thousands of stops are made and
        /// looked through without counting references to a text.
        let file: Int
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
    private let paths: [String]
    /// Which stops are in each file.
    private let files: [Range<Int>]
    private let places: [String: Int]

    /// - Parameter folded: Files drawn as a header alone, where the cursor stops once.
    public init(through files: [ChangedFile], folded: Set<String> = [], isSplit: Bool = false) {
        var stops: [Stop] = []
        stops.reserveCapacity(files.reduce(0) { $0 + $1.hunks.reduce(0) { $0 + $1.lines.count } } + files.count)

        self.files = files.enumerated().map { place, file in
            let first = stops.count
            if folded.contains(file.path) || file.hunks.isEmpty {
                stops.append(Stop(file: place, old: nil, new: nil, isChange: false))
            } else if isSplit {
                for pair in file.hunks.lazy.flatMap(\.pairs) {
                    stops.append(Stop(
                        file: place, old: pair.old?.id, new: pair.new?.id,
                        isChange: (pair.old ?? pair.new)?.kind != .unchanged
                    ))
                }
            } else {
                for hunk in file.hunks {
                    for line in hunk.lines { stops.append(Stop(file: place, old: nil, new: line.id, isChange: line.kind != .unchanged)) }
                }
            }
            return first..<stops.count
        }
        self.stops = stops
        paths = files.map(\.path)
        places = Dictionary(paths.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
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
        let wanted = byFile(places)
        let here = cursor.flatMap(index(of:)) ?? -1

        return backwards
            ? closest(of: wanted, in: 0..<max(here, 0), backwards: true)
                ?? closest(of: wanted, in: max(here, 0)..<stops.count, backwards: true)
            : closest(of: wanted, in: (here + 1)..<stops.count, backwards: false)
                ?? closest(of: wanted, in: 0..<(here + 1), backwards: false)
    }

    public func contains(_ cursor: DiffCursor) -> Bool { index(of: cursor) != nil }
}

private extension DiffCourse {
    /// Places by the file they are in. Those of one file mostly come together, and then it is
    /// looked up once.
    func byFile(_ cursors: [DiffCursor]) -> [Int: [DiffCursor]] {
        var byFile: [Int: [DiffCursor]] = [:]
        var rest = cursors[...]
        while let path = rest.first?.path {
            let together = rest.prefix { $0.path == path }
            if let file = places[path] { byFile[file, default: []] += together }
            rest = rest[together.endIndex...]
        }
        return byFile
    }

    /// The first of some places in a part of the course, or the last. There can be thousands of
    /// them, so it goes from file to file and stops at the first one it meets.
    func closest(of wanted: [Int: [DiffCursor]], in part: Range<Int>, backwards: Bool) -> DiffCursor? {
        for file in wanted.keys.sorted(by: backwards ? (>) : (<)) {
            let stretch = files[file].clamped(to: part)
            guard !stretch.isEmpty, let cursors = wanted[file] else { continue }

            // Of two places in one row, the first one counts, or the last when going back.
            let order = Dictionary(
                cursors.enumerated().map { ($1.position, $0) },
                uniquingKeysWith: { backwards ? max($0, $1) : min($0, $1) }
            )
            func place(at index: Int) -> DiffCursor? {
                var found: [Int] = []
                if let old = stops[index].old, let place = order[old] { found.append(place) }
                if let new = stops[index].new, let place = order[new] { found.append(place) }
                // Without a line it is the top of the file.
                if index == files[file].lowerBound, let place = order[nil] { found.append(place) }
                return (backwards ? found.max() : found.min()).map { cursors[$0] }
            }
            let place = backwards
                ? stretch.reversed().lazy.compactMap(place).first
                : stretch.lazy.compactMap(place).first
            if let place { return place }
        }
        return nil
    }

    func cursor(at stop: Stop, on side: Motion.Side) -> DiffCursor {
        DiffCursor(path: paths[stop.file], position: stop.position(on: side), side: side)
    }

    func index(of cursor: DiffCursor) -> Int? {
        guard let stretch = places[cursor.path].map({ files[$0] }) else { return nil }
        guard let position = cursor.position else { return stretch.first }
        return stretch.first { stops[$0].old == position || stops[$0].new == position }
    }

    /// Counts by the new lines, or by the old ones in a file that has no others.
    func index(ofLine number: Int, in path: String) -> Int? {
        guard let stretch = places[path].map({ files[$0] }) else { return nil }
        let isDeleted = !stretch.contains { stops[$0].new?.isNew == true }

        return stretch.first { index in
            guard let position = stops[index].new ?? stops[index].old else { return false }
            return position.isNew != isDeleted && position.number >= number
        } ?? stretch.last
    }

    func startsChange(at index: Int) -> Bool {
        guard stops[index].isChange else { return false }
        return index == 0 || !stops[index - 1].isChange || startsFile(at: index)
    }

    func startsFile(at index: Int) -> Bool {
        index == 0 || stops[index - 1].file != stops[index].file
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
