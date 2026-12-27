import Foundation
import PullRequests

/// One person's reading of a pull request at one revision, with everything they marked.
///
/// Comments are always in reading order: by file, then by the line they end on, then by when
/// they were written. A comment's number is its place in that order, and the same number is
/// used in the diff and in the prompt.
public struct Review: Hashable, Codable, Sendable, Identifiable {
    public private(set) var pullRequest: PullRequest
    public private(set) var comments: [Comment]
    public private(set) var openedAt: Date

    public init(of pullRequest: PullRequest, openedAt: Date = .now) {
        self.pullRequest = pullRequest
        self.comments = []
        self.openedAt = openedAt
    }

    public var id: PullRequestLink { pullRequest.link }
}

extension Review {
    /// Ignores empty text, so an abandoned composer never becomes a comment.
    @discardableResult
    public mutating func comment(on passage: Passage, saying text: String) -> Comment.ID? {
        guard let text = text.meaningful else { return nil }

        let comment = Comment(passage: passage, text: text)
        comments.append(comment)
        sortComments()
        return comment.id
    }

    /// Clearing the text removes the comment.
    public mutating func rewrite(_ id: Comment.ID, as text: String) {
        guard let text = text.meaningful else { return remove(id) }
        guard let index = comments.firstIndex(where: { $0.id == id }) else { return }
        comments[index].text = text
    }

    public mutating func remove(_ id: Comment.ID) {
        comments.removeAll { $0.id == id }
    }

    public mutating func reopen(at date: Date = .now) {
        openedAt = date
    }

    /// Moves on to the revision a second pass looked at, keeping the comments whose code is
    /// still there. The others were dealt with, or need to be written again.
    public mutating func moveOn(from secondPass: SecondPass) {
        pullRequest = secondPass.pullRequest
        comments = comments.compactMap { comment in
            guard case .untouched(let passage) = secondPass.outcomes[comment.id] else { return nil }

            var comment = comment
            comment.passage = passage
            return comment
        }
        sortComments()
    }
}

extension Review {
    public func number(of comment: Comment) -> Int {
        (comments.firstIndex { $0.id == comment.id } ?? comments.count) + 1
    }

    /// The number a new comment on this passage would get.
    public func number(forNew passage: Passage) -> Int {
        var review = self
        let comment = Comment(passage: passage, text: "")
        review.comments.append(comment)
        review.sortComments()
        return review.number(of: comment)
    }

    public func comments(in file: ChangedFile) -> [Comment] {
        comments.filter { $0.passage.path == file.path }
    }

    private mutating func sortComments() {
        let place = ReadingOrder(of: pullRequest)
        comments = comments
            .enumerated()
            .map { (comment: $1, place: place(of: $1.passage) + [$0]) }
            .sorted { $0.place.lexicographicallyPrecedes($1.place) }
            .map(\.comment)
    }
}

/// Turns a passage into its place in the pull request: file, then last line.
private struct ReadingOrder {
    private let places: [String: [LinePosition: Int]]
    private let files: [String: Int]

    init(of pullRequest: PullRequest) {
        files = Dictionary(
            pullRequest.files.enumerated().map { ($1.path, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        places = Dictionary(
            pullRequest.files.map { file in
                let lines = file.hunks.flatMap(\.lines).enumerated().map { ($1.id, $0) }
                return (file.path, Dictionary(lines, uniquingKeysWith: { first, _ in first }))
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    func callAsFunction(of passage: Passage) -> [Int] {
        [
            files[passage.path] ?? .max,
            places[passage.path]?[passage.lastPosition] ?? .max,
        ]
    }
}

private extension String {
    /// The trimmed text, or `nil` when there is nothing to say.
    var meaningful: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
