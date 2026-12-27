import Observation
import PullRequests

/// What the reviewer is in the middle of: lines being marked and a comment being written.
/// It becomes part of the review when it is saved.
@MainActor
@Observable
public final class Markup {
    public struct Draft: Hashable {
        public let passage: Passage
        /// Its place in the review, and in the prompt.
        public let number: Int
        public var text: String
        /// Set when rewriting a comment instead of adding one.
        public let comment: Comment.ID?
        private let original: String

        init(on passage: Passage, number: Int, rewriting comment: Comment? = nil) {
            self.passage = passage
            self.number = number
            self.comment = comment?.id
            original = comment?.text ?? ""
            text = original
        }

        /// A comment has to say something before it can be saved.
        public var isWritten: Bool { !text.allSatisfy(\.isWhitespace) }

        /// Whether leaving it now would lose something.
        public var hasNewWords: Bool { isWritten && text != original }
    }

    public var selection: Selection?
    public var draft: Draft?

    public init() {}
}

extension Markup {
    /// Starts a selection, or stretches the current one if it is in the same file.
    public func mark(_ position: LinePosition, in path: String, extending: Bool) {
        selection = if extending, let selection, selection.path == path {
            selection.extended(to: position)
        } else {
            Selection(path: path, anchor: position)
        }
    }

    /// Turns the selection into a comment waiting for its words.
    public func beginComment(in review: Review) {
        guard
            let selection,
            let file = review.pullRequest.file(at: selection.path),
            let passage = selection.passage(in: file)
        else { return }

        draft = Draft(on: passage, number: review.number(forNew: passage))
        self.selection = nil
    }

    public func beginRewriting(_ comment: Comment, in review: Review) {
        draft = Draft(on: comment.passage, number: review.number(of: comment), rewriting: comment)
        selection = nil
    }

    public func save(to desk: ReviewDesk) {
        guard let draft else { return }

        if let comment = draft.comment {
            desk.rewrite(comment, as: draft.text)
        } else {
            desk.comment(on: draft.passage, saying: draft.text)
        }
        clear()
    }

    public func clear() {
        selection = nil
        draft = nil
    }

    /// A saved comment's number, counting the new one being written if that comes before it.
    public func number(of comment: Comment, in review: Review) -> Int {
        number(counting: review.number(of: comment))
    }

    /// The same for a comment whose place in the review is known, without looking for it.
    public func number(counting number: Int) -> Int {
        guard let draft, draft.comment == nil, draft.number <= number else { return number }
        return number + 1
    }

    /// The lines of a file that are selected or being commented on.
    public func passage(in file: ChangedFile) -> Passage? {
        if let draft, draft.passage.path == file.path { return draft.passage }
        return selection?.passage(in: file)
    }
}
