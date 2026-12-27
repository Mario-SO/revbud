/// The files open in one pane, in the order of their tabs. One of them shows, unless there are none.
public struct FileTabs: Hashable, Sendable {
    public private(set) var paths: [String] = []
    public private(set) var selected: String?

    /// Without files.
    public init() {}

    public init(_ path: String) {
        paths = [path]
        selected = path
    }

    public var isEmpty: Bool { paths.isEmpty }

    /// Selects the tab of a file. Without one, it gets a new tab after the selected one, or
    /// where it is asked for.
    public mutating func open(_ path: String, at index: Int? = nil) {
        if !paths.contains(path) {
            let next = selected.flatMap(paths.firstIndex).map { $0 + 1 } ?? paths.count
            paths.insert(path, at: min(max(index ?? next, 0), paths.count))
        } else if let index {
            move(path, to: index)
        }
        selected = path
    }

    /// Takes a tab away. When it was the selected one, the next takes its place, or the one
    /// before it at the end.
    public mutating func close(_ path: String) {
        guard let index = paths.firstIndex(of: path) else { return }
        paths.remove(at: index)
        if selected == path { selected = paths.isEmpty ? nil : paths[min(index, paths.count - 1)] }
    }

    /// Goes to the tab some places further, or back when negative, round and round.
    public mutating func turn(by count: Int) {
        guard let index = selected.flatMap(paths.firstIndex) else { return }
        let place = (index + count) % paths.count
        selected = paths[place < 0 ? place + paths.count : place]
    }

    /// Goes to a tab by its number, counting from one. Past the end is the last.
    public mutating func select(number: Int) {
        guard !paths.isEmpty else { return }
        selected = paths[min(max(number, 1), paths.count) - 1]
    }

    /// - Parameter index: Its place among the others once it is there.
    private mutating func move(_ path: String, to index: Int) {
        paths.removeAll { $0 == path }
        paths.insert(path, at: min(max(index, 0), paths.count))
    }
}

/// What a tab is called.
public struct TabName: Hashable, Sendable {
    public let file: String
    /// As much of the folder as it takes to tell the file from others with its name.
    public let folder: String?

    public static func names(of paths: [String]) -> [String: TabName] {
        let parts = Dictionary(paths.map { ($0, $0.split(separator: "/").map(String.init)) }, uniquingKeysWith: { first, _ in first })
        return parts.reduce(into: [:]) { names, entry in
            let (path, own) = entry
            let others = parts.filter { $0.key != path && $0.value.last == own.last }.map { Array($0.value.dropLast()) }
            let folders = Array(own.dropLast())
            let count = others.isEmpty ? 0 : (0...folders.count).first { count in
                count > 0 && !others.contains { $0.suffix(count) == folders.suffix(count) }
            } ?? folders.count

            names[path] = TabName(file: own.last ?? path, folder: count == 0 ? nil : folders.suffix(count).joined(separator: "/"))
        }
    }
}

/// How the tabs of a pane share the room for them: all the same width, and never too narrow to
/// read. What doesn't fit is scrolled to.
public struct TabRow: Hashable, Sendable {
    public static let smallestTab = 140.0

    public let count: Int
    public let tabWidth: Double

    public init(count: Int, width: Double) {
        self.count = count
        tabWidth = max(Self.smallestTab, width / Double(max(1, count)))
    }

    public var length: Double { tabWidth * Double(count) }

    /// The tab at a distance from the start of the row, or the closest one.
    public func index(at x: Double) -> Int { min(max(Int((x / tabWidth).rounded(.down)), 0), max(0, count - 1)) }
}
