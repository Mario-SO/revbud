import PullRequests
import Reviews

/// How a line is marked, which decides what is drawn over it.
public struct LineMark: Hashable, Sendable {
    public enum Stage: Hashable, Sendable {
        /// Part of the selection, or of the comment being written.
        case current
        /// Part of a comment that was saved.
        case saved
    }

    public let stage: Stage
    /// The bracket turns in at its top here.
    public let opens: Bool
    /// The bracket turns in at its bottom here, because no comment below it carries it on.
    public let closes: Bool

    public init(_ stage: Stage, opens: Bool, closes: Bool) {
        self.stage = stage
        self.opens = opens
        self.closes = closes
    }
}

/// Every mark in one file, gathered once so that drawing a line only looks its own up.
public struct LineMarks: Equatable, Sendable {
    public static let none = LineMarks([:])

    private let marks: [LinePosition: LineMark]

    private init(_ marks: [LinePosition: LineMark]) { self.marks = marks }

    /// - Parameter notesFollowLines: Whether this app writes comments under their lines, where
    ///   the bracket runs on into the comment's number.
    /// - Parameter hidden: Comments that aren't shown.
    @MainActor
    public init(
        in file: ChangedFile, of review: Review, markup: Markup, notesFollowLines: Bool, leavingOut hidden: Set<Comment.ID> = []
    ) {
        var marks: [LinePosition: LineMark] = [:]

        for comment in review.comments(in: file) where !hidden.contains(comment.id) {
            if let passage = comment.passage { marks.draw(passage, .saved, closes: !notesFollowLines) }
        }
        if let current = markup.passage(in: file) {
            marks.draw(current, .current, closes: !notesFollowLines || markup.draft == nil)
        }
        self.marks = marks
    }

    public subscript(line: DiffLine) -> LineMark? { marks[line.id] }

    /// One mark for the two lines of a row in a split diff. Its bracket turns where either does.
    public subscript(pair: LinePair) -> LineMark? {
        let both = [pair.old, pair.new].compactMap { $0.flatMap { self[$0] } }
        guard let first = both.first else { return nil }

        return LineMark(
            both.contains { $0.stage == .current } ? .current : first.stage,
            opens: both.contains(where: \.opens),
            closes: both.contains(where: \.closes)
        )
    }
}

private extension [LinePosition: LineMark] {
    /// Where two comments overlap, one bracket runs through both.
    mutating func draw(_ passage: Passage, _ stage: LineMark.Stage, closes: Bool) {
        for line in passage.lines {
            let below = self[line.id].flatMap { $0.stage == stage ? $0 : nil }

            self[line.id] = LineMark(
                stage,
                opens: line.id == passage.lines.first?.id && below?.opens ?? true,
                closes: closes && line.id == passage.lastPosition && below?.closes ?? true
            )
        }
    }
}
