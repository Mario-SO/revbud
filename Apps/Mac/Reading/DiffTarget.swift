import DesignSystem
import Reviews

/// Somewhere in the diff to scroll to.
struct DiffTarget: Hashable {
    let path: String
    /// `nil` for the top of the file.
    var row: DiffRow.ID?
}

extension DiffTarget {
    init(_ comment: Comment) {
        self.init(path: comment.passage.path, row: .comment(comment.id))
    }
}
