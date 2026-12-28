import Appearance
import PullRequests

/// Finds the roles in a file's code with highlight.js, which runs inside the app.
///
/// A diff only holds pieces of a file. highlight.js reads any piece from its first line, where
/// a parser would need the whole file.
public actor HighlightJS: SyntaxHighlighter {
    private static let mostLines = 10_000
    private static let longestLine = 5_000

    private lazy var script = Script()

    private var kept: [ChangedFile: Kept] = [:]
    /// How many lines the files in `kept` have together.
    private var linesKept = 0
    private let mostLinesKept: Int
    /// Goes up with every file that is asked for, to tell which was needed last.
    private var clock = 0

    private struct Kept {
        let highlights: SyntaxHighlights
        let lines: Int
        var lastUsed: Int
    }

    /// - Parameter lines: How many it remembers. It is more than most pull requests have, so that
    ///   going through one again, or coming back to it, reads nothing twice.
    public init(remembering lines: Int = 50_000) {
        mostLinesKept = lines
    }

    public func highlight(_ file: ChangedFile) async -> SyntaxHighlights {
        let lines = file.hunks.reduce(0) { $0 + $1.lines.count }
        guard lines > 0, lines <= Self.mostLines, let language = Language.name(for: file) else { return .none }

        clock += 1
        if let known = kept.index(forKey: file) {
            kept.values[known].lastUsed = clock
            return kept.values[known].highlights
        }

        var spans: [LinePosition: [SyntaxHighlights.Span]] = [:]

        for hunk in file.hunks {
            // Whoever asked has gone, so half an answer is no use and must not be kept.
            guard !Task.isCancelled else { return .none }

            let old = read(hunk.lines.filter { $0.kind != .added }, as: language) { $0.kind == .removed }
            let new = read(hunk.lines.filter { $0.kind != .removed }, as: language) { $0.kind != .removed }

            spans.merge(old) { first, _ in first }
            spans.merge(new) { first, _ in first }
        }

        let highlights = SyntaxHighlights(spans)
        keep(Kept(highlights: highlights, lines: lines, lastUsed: clock), for: file)
        return highlights
    }

    /// Reads one side of a hunk as a single text, because a comment or a string can run over
    /// several lines, and answers for the lines that are wanted.
    private func read(
        _ lines: [DiffLine],
        as language: String,
        wanting isWanted: (DiffLine) -> Bool
    ) -> [LinePosition: [SyntaxHighlights.Span]] {
        guard lines.contains(where: isWanted) else { return [:] }

        // A line this long was written by a machine. It is left out, and so stays plain.
        let texts = lines.map { $0.text.utf16.count > Self.longestLine ? "" : $0.text }
        let found = script.spans(in: texts.joined(separator: "\n"), as: language).split(over: texts)

        return zip(lines, found).reduce(into: [:]) { spans, line in
            if isWanted(line.0), !line.1.isEmpty { spans[line.0.id] = line.1 }
        }
    }

    /// Forgets what nobody has asked for in the longest time, to make room.
    private func keep(_ new: Kept, for file: ChangedFile) {
        while linesKept + new.lines > mostLinesKept, let oldest = kept.min(by: { $0.value.lastUsed < $1.value.lastUsed }) {
            linesKept -= oldest.value.lines
            kept[oldest.key] = nil
        }
        linesKept += new.lines
        kept[file] = new
    }
}

private extension [SyntaxHighlights.Span] {
    /// Cuts the spans of a text where its lines end, and counts them from the start of each line.
    func split(over lines: [String]) -> [[SyntaxHighlights.Span]] {
        var start = 0
        var next = startIndex

        return lines.map { line in
            let end = start + line.utf16.count
            defer { start = end + 1 }
            guard start < end else { return [] }

            while next < endIndex, self[next].range.upperBound <= start { next += 1 }

            return self[next...].prefix { $0.range.lowerBound < end }.map { span in
                let range = span.range.clamped(to: start..<end)
                return SyntaxHighlights.Span(range.lowerBound - start..<range.upperBound - start, span.role)
            }
        }
    }
}
