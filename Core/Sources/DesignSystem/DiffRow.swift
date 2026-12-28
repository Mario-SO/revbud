import PullRequests
import Reviews

/// Everything that can take up a row in a diff, flattened so a lazy list can draw only what is
/// on screen. There are thousands, and they are copied a lot, so each is kept in one place.
public indirect enum DiffRow: Hashable, Identifiable {
    case gap(Gap)
    case line(DiffLine)
    /// The old and the new line beside each other, in a split diff.
    case pair(LinePair)
    case comment(Comment)
    case draft(Markup.Draft)
    /// What others said on GitHub.
    case discussion(Discussion)

    public enum ID: Hashable {
        case gap(Int)
        case line(LinePosition)
        case comment(Comment.ID)
        case draft
        case discussion(Discussion.ID)
    }

    public var id: ID {
        switch self {
        case .gap(let gap): .gap(gap.start)
        case .line(let line): .line(line.id)
        case .pair(let pair): .line(pair.position)
        case .comment(let comment): .comment(comment.id)
        case .draft: .draft
        case .discussion(let discussion): .discussion(discussion.id)
        }
    }
}

extension LinePair {
    /// A row goes by its new line, and by the old one where there is nothing new.
    var position: LinePosition { (new ?? old)?.id ?? .new(0) }
}

extension ChangedFile {
    /// The file's lines with a gap where some are left out, and what was said about them under the last
    /// line it is about: first on GitHub, then in this review. What is about the whole file comes
    /// before its lines. A draft takes the place of the comment it rewrites.
    public func rows(
        comments: [Comment] = [], draft: Markup.Draft? = nil, discussions: [Discussion] = [], isSplit: Bool = false
    ) -> [DiffRow] {
        let comments = Dictionary(grouping: comments, by: \.passage?.lastPosition)
        let discussions = Dictionary(grouping: discussions, by: \.position)
        let draft = draft?.subject.path == path ? draft : nil

        func notes(at position: LinePosition?) -> [DiffRow] {
            let notes = comments[position] ?? []
            guard let draft, draft.passage?.lastPosition == position else { return notes.map(DiffRow.comment) }
            guard let rewritten = draft.comment else { return notes.map(DiffRow.comment) + [.draft(draft)] }
            return notes.map { $0.id == rewritten ? .draft(draft) : .comment($0) }
        }
        func talk(at position: LinePosition?) -> [DiffRow] { (discussions[position] ?? []).map(DiffRow.discussion) }

        func under(_ lines: [DiffLine?]) -> [DiffRow] {
            // An unchanged line is on both sides, and is still one line. GitHub may mean either.
            let ids = lines.compactMap { $0?.id }
            let positions = ids.first == ids.last ? Array(ids.prefix(1)) : ids
            let others = lines.compactMap { $0?.kind == .unchanged ? $0?.oldNumber.map(LinePosition.old) : nil }
            return (positions + others.prefix(1)).flatMap(talk) + positions.flatMap(notes)
        }

        let gaps = gaps
        let lines = hunks.enumerated().flatMap { index, hunk -> [DiffRow] in
            (gaps[index].map { [.gap($0)] } ?? []) + (
                isSplit
                    ? hunk.pairs.flatMap { [.pair($0)] + under([$0.old, $0.new]) }
                    : hunk.lines.flatMap { [.line($0)] + under([$0]) }
            )
        }
        return talk(at: nil) + notes(at: nil) + lines + (gaps.last.flatMap(\.self).map { [.gap($0)] } ?? [])
    }

    /// The row a line is in, which in a split diff may go by the line beside it.
    public func row(of position: LinePosition, isSplit: Bool) -> DiffRow.ID {
        guard isSplit, case .old = position else { return .line(position) }
        let pair = hunks.lazy.flatMap(\.pairs).first { $0.old?.id == position }
        return .line(pair?.position ?? position)
    }
}
