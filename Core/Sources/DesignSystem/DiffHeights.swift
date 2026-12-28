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
    /// Where each row starts, counted from the top of the file, and where the last one ends.
    public let edges: [CGFloat]
    private let indexes: [DiffRow.ID?: Int]

    /// - Parameters:
    ///   - header: What comes before the first row.
    ///   - rows: A file without lines has one row without an ID.
    public init(header: CGFloat, rows: [(id: DiffRow.ID?, height: CGFloat)]) {
        edges = rows.reduce(into: [header]) { $0.append($0[$0.count - 1] + $1.height) }
        indexes = Dictionary(rows.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var height: CGFloat { edges[edges.count - 1] }

    fileprivate func span(of row: DiffRow.ID?) -> ClosedRange<CGFloat>? {
        indexes[row].map { edges[$0]...edges[$0 + 1] }
    }
}

/// How tall a whole diff is, worked out before it is drawn. What people wrote may be a little off
/// until it has been in view.
public struct DiffHeights {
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

    /// Where a row starts and ends, counted from the top of the diff.
    public func span(of place: DiffPlace) -> ClosedRange<CGFloat>? {
        guard let index = indexes[place.path], let span = files[index].heights.span(of: place.row) else { return nil }
        return (files[index].top + span.lowerBound)...(files[index].top + span.upperBound)
    }
}

/// How many lines some words take up, about. It goes by how wide a letter is on average.
public enum Wrapping {
    public static func lineCount(of text: String, columns: Double) -> Int {
        // Most lines fit, and counting bytes is quick.
        let utf8 = text.utf8
        guard Double(utf8.count) > columns || utf8.contains(UInt8(ascii: "\n")) else { return 1 }

        let width = max(columns, 1)
        var count = 1
        var column = 0.0
        /// Where the word being read started.
        var word = 0.0

        for scalar in text.unicodeScalars where scalar != "\r" {
            switch scalar {
            case "\n":
                count += 1
                (column, word) = (0, 0)
            case " ", "\t":
                // Spaces at the end hang over the edge.
                column += 1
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
