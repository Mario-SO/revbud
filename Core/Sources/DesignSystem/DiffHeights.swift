import CoreGraphics

/// Somewhere in the diff: a row, to scroll to or to say where it is.
public struct DiffPlace: Hashable {
    public let path: String
    /// `nil` for the top of the file, or for all of a file that has no rows.
    public let row: DiffRow.ID?

    public init(path: String, row: DiffRow.ID?) {
        self.path = path
        self.row = row
    }
}

/// How tall the parts of one file are.
public struct FileHeights {
    fileprivate let rows: [DiffRow.ID?]
    /// Where each row starts, counted from the top of the file, and where the last one ends.
    public let edges: [CGFloat]
    private let indexes: [DiffRow.ID?: Int]

    /// - Parameters:
    ///   - header: What comes before the first row.
    ///   - rows: A file without lines has one row without an ID.
    public init(header: CGFloat, rows: [(id: DiffRow.ID?, height: CGFloat)]) {
        self.rows = rows.map(\.id)
        edges = rows.reduce(into: [header]) { $0.append($0[$0.count - 1] + $1.height) }
        indexes = Dictionary(rows.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var height: CGFloat { edges[edges.count - 1] }

    fileprivate func span(of row: DiffRow.ID?) -> ClosedRange<CGFloat>? {
        indexes[row].map { edges[$0]...edges[$0 + 1] }
    }
}

/// How tall a whole diff is, worked out before it is drawn. A lazy stack only guesses that from
/// the rows it has drawn, and guesses anew with each one, so a scroll bar can't go by it.
///
/// The heights here may be a little off, as a comment's are. They still stay the same while
/// someone scrolls, and what is drawn is always found by its row.
public struct DiffHeights {
    /// A row, and how far down in it something is. Above it when negative.
    public struct Spot {
        public let place: DiffPlace
        public let distance: CGFloat
        public let rowHeight: CGFloat
    }

    public let total: CGFloat
    /// Every file, and where it starts.
    public let files: [(path: String, top: CGFloat, heights: FileHeights)]
    private let indexes: [String: Int]

    /// - Parameter bottom: The room left under the last file.
    public init(_ files: [(path: String, heights: FileHeights)] = [], bottom: CGFloat = 0) {
        var top: CGFloat = 0
        self.files = files.map { file in
            defer { top += file.heights.height }
            return (file.path, top, file.heights)
        }
        total = top + bottom
        indexes = Dictionary(files.enumerated().map { ($1.path, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// How far someone has scrolled, from 0 to 1, or `nil` when it can't be told.
    ///
    /// It goes by one point in view that moves from the top edge at the start to the bottom edge
    /// at the end, so both ends are reached exactly even if a height is off.
    ///
    /// - Parameter drawn: Where rows really are.
    public func progress(of visible: ClosedRange<CGFloat>, drawn: [DiffPlace: CGRect]) -> CGFloat? {
        let length = visible.upperBound - visible.lowerBound
        guard total > length, length > 0 else { return nil }

        let known = drawn.compactMap { place, frame in span(of: place).map { (frame: frame, span: $0) } }
            .sorted { $0.frame.minY < $1.frame.minY }
            .flatMap { [(y: $0.frame.minY, height: $0.span.lowerBound), (y: $0.frame.maxY, height: $0.span.upperBound)] }
        guard !known.isEmpty else { return nil }

        var progress: ClosedRange<CGFloat> = 0...1
        for _ in 0..<24 {
            let middle = (progress.lowerBound + progress.upperBound) / 2
            let isFurther = Self.height(at: visible.lowerBound + middle * length, among: known) > middle * total
            progress = isFurther ? middle...progress.upperBound : progress.lowerBound...middle
        }
        return progress.upperBound > 1 - 1e-5 ? 1 : progress.lowerBound < 1e-5 ? 0 : progress.lowerBound
    }

    /// What is at the point `progress` goes by.
    public func spot(at progress: CGFloat) -> Spot? {
        let y = progress * total
        // The last file that starts above it.
        let index = files.firstIndexSorted { $0.top > y } - 1
        guard files.indices.contains(index), !files[index].heights.rows.isEmpty else { return nil }
        let file = files[index]

        // The header counts to the first row, and the room at the end to the last.
        let edges = file.heights.edges
        let row = min(max(edges.firstIndexSorted { $0 > y - file.top } - 1, 0), file.heights.rows.count - 1)
        return Spot(
            place: DiffPlace(path: file.path, row: file.heights.rows[row]),
            distance: y - file.top - edges[row],
            rowHeight: edges[row + 1] - edges[row]
        )
    }

    /// Where a row starts and ends, counted from the top of the diff.
    public func span(of place: DiffPlace) -> ClosedRange<CGFloat>? {
        guard let index = indexes[place.path], let span = files[index].heights.span(of: place.row) else { return nil }
        return (files[index].top + span.lowerBound)...(files[index].top + span.upperBound)
    }

    /// Goes evenly from one known point to the next.
    private static func height(at y: CGFloat, among known: [(y: CGFloat, height: CGFloat)]) -> CGFloat {
        let next = known.firstIndexSorted { $0.y > y }
        guard next > 0 else { return known[0].height - (known[0].y - y) }
        let before = known[next - 1]
        guard next < known.count else { return before.height + y - before.y }
        return before.height + (known[next].height - before.height) * (y - before.y) / (known[next].y - before.y)
    }
}

private extension RandomAccessCollection where Index == Int {
    /// The first index that something is true for, when it is for all after it.
    func firstIndexSorted(where isAfter: (Element) -> Bool) -> Int {
        var (low, high) = (startIndex, endIndex)
        while low < high {
            let middle = (low + high) / 2
            if isAfter(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}

/// How many lines a text takes up where every character is as wide as the next.
public enum Wrapping {
    /// - Parameter indentShare: How much of the width the indent may take up at most, for text
    ///   that goes on under its own start. Nil when it goes on at the edge.
    public static func lineCount(of text: String, columns: Double, tabWidth: Int = 4, indentShare: Double? = nil) -> Int {
        // Most lines fit, and counting bytes is quick.
        let utf8 = text.utf8
        guard Double(utf8.count) > columns || utf8.contains(where: { $0 == UInt8(ascii: "\t") || $0 == UInt8(ascii: "\n") }) else { return 1 }

        var width = max(columns, 1)
        var count = 1
        var column = 0.0
        /// Where the word being read started.
        var word = 0.0
        var isIndent = indentShare != nil

        for scalar in text.unicodeScalars where scalar != "\r" {
            if isIndent {
                if scalar == " " { column += 1; continue }
                if scalar == "\t" { column += Double(tabWidth - Int(column) % tabWidth); continue }
                isIndent = false
                width = max(width - min(column, width * (indentShare ?? 0)), 1)
                column = 0
            }
            switch scalar {
            case "\n":
                count += 1
                (column, word) = (0, 0)
            case " ", "\t":
                // Spaces at the end hang over the edge.
                column += scalar == " " ? 1 : Double(tabWidth - Int(column) % tabWidth)
                word = column
            default:
                let size = scalar.isASCII ? 1 : scalar.properties.isEmojiPresentation || scalar.value >= 0x2E80 ? 1.65 : 1
                if column + size > width {
                    count += 1
                    // The word goes along, unless it fills the line on its own.
                    column = word > 0 && word < column ? column - word : 0
                    word = 0
                }
                column += size
                if scalar == "-" { word = column }
            }
        }
        return count
    }
}
