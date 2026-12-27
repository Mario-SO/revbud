import PullRequests
import Reviews

/// Everything that can take up a row in a diff, flattened so a lazy list can draw only what is
/// on screen.
public enum DiffRow: Hashable, Identifiable {
    case gap(String?, after: Int)
    case line(DiffLine)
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
        case .comment(let comment): .comment(comment.id)
        case .draft: .draft
        }
    }
}

extension ChangedFile {
    /// The file's lines with a gap before each hunk, and each comment under the last line it is
    /// about. A draft takes the place of the comment it rewrites.
    public func rows(comments: [Comment] = [], draft: Markup.Draft? = nil) -> [DiffRow] {
        let comments = Dictionary(grouping: comments.filter { $0.id != draft?.comment }, by: \.passage.lastPosition)
        let draft = draft?.passage.path == path ? draft : nil

        return hunks.enumerated().flatMap { index, hunk -> [DiffRow] in
            [.gap(hunk.context, after: index)] + hunk.lines.flatMap { line -> [DiffRow] in
                let notes = (comments[line.id] ?? []).map(DiffRow.comment)
                let composer = draft.flatMap { $0.passage.lastPosition == line.id ? DiffRow.draft($0) : nil }
                return [.line(line)] + notes + [composer].compactMap(\.self)
            }
        }
    }
}
