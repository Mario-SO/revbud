import Foundation
import PullRequests

/// A review that is on GitHub.
public struct PostedReview: Hashable, Sendable {
    /// GitHub's number for it. Nil if its answer couldn't be read.
    public let id: Int?
    /// Where it can be read.
    public let page: URL

    public init(id: Int?, page: URL) {
        self.id = id
        self.page = page
    }
}

/// Something on GitHub that may be a comment from here.
enum PostedCopy {
    /// Under some lines.
    case discussion(Discussion)
    /// In the text of a review, where several may have gone.
    case text(Message)

    /// How a copy can be told, the surest way first. Every comment is tried with one before the
    /// next, so that two under the same line find their own.
    enum Clue: CaseIterable {
        case everything
        /// The words may have been changed on GitHub since.
        case reviewAndPlace
        /// The code may have moved since.
        case reviewAndWords
        /// Older reviews only know that a comment was posted.
        case authorPlaceAndWords
    }

    static func all(in conversation: Conversation) -> [PostedCopy] {
        conversation.discussions.map(discussion) + conversation.messages.filter { $0.review != nil }.map(text)
    }

    var id: Message.ID {
        switch self {
        case .discussion(let discussion): discussion.id
        case .text(let message): message.id
        }
    }

    var isForOne: Bool { if case .discussion = self { true } else { false } }

    /// - Parameters:
    ///   - review: What the comment was posted with, if that is known.
    ///   - reader: Who posted it.
    func fits(_ comment: Comment, by clue: Clue, review: Int?, reader: String?) -> Bool {
        switch clue {
        case .everything: isFrom(review) && isAtPlace(of: comment) && hasWords(of: comment)
        case .reviewAndPlace: isFrom(review) && isAtPlace(of: comment)
        case .reviewAndWords: isFrom(review) && isInFile(of: comment) && hasWords(of: comment)
        case .authorPlaceAndWords: review == nil && isBy(reader) && isAtPlace(of: comment) && hasWords(of: comment)
        }
    }

    private var message: Message {
        switch self {
        case .discussion(let discussion): discussion.messages[0]
        case .text(let message): message
        }
    }

    private func isFrom(_ review: Int?) -> Bool { review != nil && message.review == review }

    private func isBy(_ reader: String?) -> Bool { reader.map { $0.lowercased() == message.author.lowercased() } ?? false }

    private func isInFile(of comment: Comment) -> Bool {
        if case .discussion(let discussion) = self { comment.passage?.path == discussion.path } else { false }
    }

    private func isAtPlace(of comment: Comment) -> Bool {
        switch (self, comment.subject) {
        case (.discussion(let discussion), .lines(let passage)):
            discussion.path == passage.path && [discussion.position, discussion.firstPosition].contains(passage.lastPosition)
        case (.text(let message), .pullRequest): !message.text.isEmpty
        default: false
        }
    }

    private func hasWords(of comment: Comment) -> Bool {
        switch self {
        case .discussion: message.text.plain == comment.text.plain
        case .text: message.text.plain.contains(comment.text.plain)
        }
    }
}

private extension String {
    /// GitHub may end lines its own way.
    var plain: String { replacing("\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }
}
