import PullRequests
import Reviews

/// Everything that can take up a row in a diff, flattened so a lazy list can draw only what is
/// on screen.
public enum DiffRow: Hashable, Identifiable {
    case gap(String?, after: Int)
    case line(DiffLine)
    /// The old and the new line beside each other, in a split diff.
    case pair(LinePair)
    case comment(Comment)
    case draft(Markup.Draft)

    public enum ID: Hashable {
        case gap(Int)
        case line(LinePosition)
        case comment(Comment.ID)
        case draft
    }

    public var id: ID {
        switch self {
        case .gap(_, let index): .gap(index)
        case .line(let line): .line(line.id)
        case .pair(let pair): .line(pair.position)
        case .comment(let comment): .comment(comment.id)
        case .draft: .draft
        }
    }
}

extension LinePair {
    /// A row goes by its new line, and by the old one where there is nothing new.
    var position: LinePosition { (new ?? old)?.id ?? .new(0) }
}

extension ChangedFile {
    /// The file's lines with a gap where some are left out, and each comment under the last line it is
    /// about. A draft takes the place of the comment it rewrites.
    public func rows(comments: [Comment] = [], draft: Markup.Draft? = nil, isSplit: Bool = false) -> [DiffRow] {
        let comments = Dictionary(grouping: comments, by: \.passage.lastPosition)
        let draft = draft?.passage.path == path ? draft : nil

        func notes(under position: LinePosition) -> [DiffRow] {
            let notes = comments[position] ?? []
            guard let draft, draft.passage.lastPosition == position else { return notes.map(DiffRow.comment) }
            guard let rewritten = draft.comment else { return notes.map(DiffRow.comment) + [.draft(draft)] }
            return notes.map { $0.id == rewritten ? .draft(draft) : .comment($0) }
        }

        return hunks.enumerated().flatMap { index, hunk -> [DiffRow] in
            (hunk.isStartOfFile ? [] : [.gap(hunk.context, after: index)]) + (
                isSplit
                    ? hunk.pairs.flatMap { [.pair($0)] + $0.positions.flatMap(notes) }
                    : hunk.lines.flatMap { [.line($0)] + notes(under: $0.id) }
            )
        }
    }

    /// The row a line is in, which in a split diff may go by the line beside it.
    public func row(of position: LinePosition, isSplit: Bool) -> DiffRow.ID {
        guard isSplit, case .old = position else { return .line(position) }
        let pair = hunks.lazy.flatMap(\.pairs).first { $0.old?.id == position }
        return .line(pair?.position ?? position)
    }
}

private extension Hunk {
    var isStartOfFile: Bool { lines.first.map { ($0.newNumber ?? $0.oldNumber) == 1 } ?? false }
}

private extension LinePair {
    /// An unchanged line is on both sides, and is still one line.
    var positions: [LinePosition] {
        let positions = [old?.id, new?.id].compactMap(\.self)
        return positions.first == positions.last ? Array(positions.prefix(1)) : positions
    }
}
