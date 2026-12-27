import Foundation
import PullRequests

/// Where a text appears in the lines of some files.
public struct SearchMatches: Hashable, Sendable {
    public let text: String
    /// The lines with a match, in reading order.
    public let places: [DiffCursor]
    private let ranges: [String: [LinePosition: [Range<Int>]]]

    /// Capital letters matter only when the text has some.
    public init(of text: String, in files: [ChangedFile]) {
        self.text = text

        var places: [DiffCursor] = []
        var ranges: [String: [LinePosition: [Range<Int>]]] = [:]
        let options: NSString.CompareOptions = text.contains(where: \.isUppercase) ? .literal : .caseInsensitive

        if !text.isEmpty {
            for file in files {
                for line in file.hunks.lazy.flatMap(\.lines) {
                    let found = Self.ranges(of: text, in: line.text, options: options)
                    guard !found.isEmpty else { continue }
                    places.append(DiffCursor(path: file.path, position: line.id))
                    ranges[file.path, default: [:]][line.id] = found
                }
            }
        }
        self.places = places
        self.ranges = ranges
    }

    /// Counted in UTF-16 units from the start of the line.
    public func ranges(at position: LinePosition, in path: String) -> [Range<Int>] {
        ranges[path]?[position] ?? []
    }

    private static func ranges(of text: String, in line: String, options: NSString.CompareOptions) -> [Range<Int>] {
        let line = line as NSString
        var found: [Range<Int>] = []
        var rest = NSRange(location: 0, length: line.length)

        while true {
            let match = line.range(of: text, options: options, range: rest)
            guard match.location != NSNotFound, match.length > 0 else { return found }
            found.append(match.location..<NSMaxRange(match))
            rest = NSRange(location: NSMaxRange(match), length: line.length - NSMaxRange(match))
        }
    }
}
