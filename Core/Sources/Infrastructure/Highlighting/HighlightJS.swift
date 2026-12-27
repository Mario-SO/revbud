import Appearance
import PullRequests

/// Finds the roles in a file's code with highlight.js, which runs inside the app.
///
/// A diff only holds pieces of a file. highlight.js reads any piece from its first line, where
/// a parser would need the whole file.
public actor HighlightJS: SyntaxHighlighter {
    private static let mostLines = 10_000
    private static let longestLine = 5_000
    private static let filesKept = 200

    private lazy var script = Script()

    private var kept: [ChangedFile: SyntaxHighlights] = [:]
    /// The files in `kept`, oldest first.
    private var order: [ChangedFile] = []

    public init() {}

    public func highlight(_ file: ChangedFile) async -> SyntaxHighlights {
        guard
            let language = Language.name(for: file),
            file.hunks.reduce(0, { $0 + $1.lines.count }) <= Self.mostLines
        else { return .none }

        if let known = kept[file] { return known }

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
        keep(highlights, for: file)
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

    private func keep(_ highlights: SyntaxHighlights, for file: ChangedFile) {
        if order.count == Self.filesKept { kept[order.removeFirst()] = nil }
        order.append(file)
        kept[file] = highlights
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
