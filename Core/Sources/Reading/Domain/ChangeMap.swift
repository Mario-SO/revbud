import CoreGraphics
import PullRequests

/// A pull request from above: a block for each file, larger the more changed in it, next to the
/// others of its folder. The order is the one they are read in.
public struct ChangeMap: Hashable, Sendable {
    public struct Block: Hashable, Sendable {
        public let path: String
        public let frame: CGRect
    }

    public struct Folder: Hashable, Sendable {
        /// Empty for the top level.
        public let path: String
        /// Where its name goes.
        public let label: CGRect
    }

    public let blocks: [Block]
    public let folders: [Folder]
    public let height: CGFloat

    private static let labelHeight: CGFloat = 20
    private static let gap: CGFloat = 4
    /// The least a block needs for a name and for a finger.
    public static let smallest = CGSize(width: 58, height: 50)

    /// - Parameter height: What it fills if it can. With many files it gets taller, and scrolls.
    public init(of files: [ChangedFile], width: CGFloat, height: CGFloat) {
        var map = ChangeMap(laying: files, width: width, height: height)
        // Sizes that are far apart can squeeze a small file. More height helps them all.
        for _ in 0..<8 where map.blocks.contains(where: { $0.frame.width < Self.smallest.width * 0.72 || $0.frame.height < Self.smallest.height * 0.62 }) {
            map = ChangeMap(laying: files, width: width, height: map.height * 1.15)
        }
        self = map
    }

    private init(laying files: [ChangedFile], width: CGFloat, height wanted: CGFloat) {
        var order: [String] = []
        var groups: [String: [Item]] = [:]
        for file in files {
            let folder = file.folder ?? ""
            if groups[folder] == nil { order.append(folder) }
            // The root, or a lockfile would leave no room for anything else.
            let weight = max(Double(file.additions + file.deletions).squareRoot(), 7)
            groups[folder, default: []].append(Item(path: file.path, weight: min(weight, 46)))
        }

        let folderItems = order.map { folder in
            let files = groups[folder] ?? []
            return Item(path: folder, weight: files.reduce(0) { $0 + $1.weight } + 5, count: files.count)
        }
        let room = Double(files.count) * Self.smallest.width * Self.smallest.height * 1.45
        let height = max(wanted, room / max(width, 1) + CGFloat(order.count) * Self.labelHeight * 0.6)

        var blocks: [Block] = []
        var folders: [Folder] = []
        let areas = Self.rows(of: folderItems, in: CGRect(x: 0, y: 0, width: width, height: height), atMost: 4) { item, frame in
            // Every folder has to fit the smallest blocks of its files.
            let perRow = max(1, (frame.width / Self.smallest.width).rounded(.down))
            let rows = (Double(item.count) / perRow).rounded(.up)
            let missing = max(0, rows * Self.smallest.height + Self.labelHeight - frame.height)
            return Self.unevenness(frame, wanted: 1.1) + missing / 12 + max(0, Self.smallest.width - frame.width)
        }
        for (folder, area) in zip(order, areas) {
            folders.append(Folder(
                path: folder, label: CGRect(x: area.minX + 5, y: area.minY + 2, width: area.width - 10, height: Self.labelHeight - 4)
            ))
            let inside = CGRect(x: area.minX, y: area.minY + Self.labelHeight, width: area.width, height: max(area.height - Self.labelHeight, 1))
            let items = groups[folder] ?? []
            let frames = Self.rows(of: items, in: inside, atMost: 6) { _, frame in
                Self.unevenness(frame, wanted: 1.25)
                    + max(0, Self.smallest.width - frame.width) * 0.6 + max(0, Self.smallest.height - 6 - frame.height) * 0.6
            }
            blocks += zip(items, frames).map { Block(path: $0.path, frame: $1.insetBy(dx: Self.gap / 2, dy: Self.gap / 2)) }
        }
        self.blocks = blocks
        self.folders = folders
        self.height = height
    }

    public func block(of path: String) -> Block? { blocks.first { $0.path == path } }

    private struct Item {
        let path: String
        let weight: Double
        var count = 1
    }

    private static func unevenness(_ frame: CGRect, wanted: Double) -> Double {
        let shape = log(max(frame.width, 1) / max(frame.height, 1) / wanted)
        return shape * shape
    }

    /// Lays items out in rows, in order, each as large as its weight says. Of all the ways to
    /// break them into rows it takes the one that costs least.
    private static func rows(
        of items: [Item], in area: CGRect, atMost longest: Int, cost: (Item, CGRect) -> Double
    ) -> [CGRect] {
        guard !items.isEmpty else { return [] }
        let sums = items.reduce(into: [0.0]) { $0.append($0[$0.count - 1] + $1.weight) }
        let all = sums[items.count]

        func row(_ range: Range<Int>, at y: CGFloat) -> [CGRect] {
            let weight = sums[range.upperBound] - sums[range.lowerBound]
            let height = area.height * weight / all
            var x = area.minX
            return range.map { index in
                let width = area.width * items[index].weight / weight
                defer { x += width }
                return CGRect(x: x, y: y, width: width, height: height)
            }
        }

        var best: [(cost: Double, start: Int)] = [(0, 0)]
        for end in 1...items.count {
            best.append((max(0, end - longest)..<end).map { start in
                let frames = row(start..<end, at: 0)
                return (best[start].cost + zip(items[start..<end], frames).reduce(0) { $0 + cost($1.0, $1.1) }, start)
            }.min { $0.cost < $1.cost }!)
        }

        var breaks: [Range<Int>] = []
        var end = items.count
        while end > 0 {
            breaks.append(best[end].start..<end)
            end = best[end].start
        }
        var y = area.minY
        return breaks.reversed().flatMap { range in
            let frames = row(range, at: y)
            y += frames[0].height
            return frames
        }
    }
}
