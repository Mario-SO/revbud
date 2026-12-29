import Foundation
import PullRequests

/// One person's reading of a pull request at one revision, with everything they marked.
///
/// Comments are always in reading order: about the whole pull request first, then by file, then by
/// the line they end on, then by when they were written. A comment's number is its place in that order, and the same number is
/// used in the diff and in the prompt.
public struct Review: Hashable, Codable, Sendable, Identifiable {
    public private(set) var pullRequest: PullRequest
    public private(set) var comments: [Comment]
    public private(set) var openedAt: Date
    /// The files the reviewer is done with, by path.
    public private(set) var viewed: Set<String>
    /// The comments that are on GitHub already.
    public private(set) var posted: Set<Comment.ID>
    /// GitHub's numbers of the reviews they went with.
    private var postedWith: [Comment.ID: Int]
    /// The same comments on GitHub, once they were seen there.
    private(set) var copies: [Comment.ID: Message.ID]

    public init(of pullRequest: PullRequest, openedAt: Date = .now) {
        self.pullRequest = pullRequest
        self.comments = []
        self.openedAt = openedAt
        self.viewed = []
        self.posted = []
        self.postedWith = [:]
        self.copies = [:]
    }

    /// Reviews saved before files could be marked as viewed, or comments posted, have no such lists.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        pullRequest = try values.decode(PullRequest.self, forKey: .pullRequest)
        comments = try values.decode([Comment].self, forKey: .comments)
        openedAt = try values.decode(Date.self, forKey: .openedAt)
        viewed = try values.decodeIfPresent(Set<String>.self, forKey: .viewed) ?? []
        posted = try values.decodeIfPresent(Set<Comment.ID>.self, forKey: .posted) ?? []
        postedWith = try values.decodeIfPresent([Comment.ID: Int].self, forKey: .postedWith) ?? [:]
        copies = try values.decodeIfPresent([Comment.ID: Message.ID].self, forKey: .copies) ?? [:]
    }

    public var id: PullRequestLink { pullRequest.link }
}

extension Review {
    /// Ignores empty text, so an abandoned composer never becomes a comment.
    @discardableResult
    public mutating func comment(on subject: Comment.Subject, saying text: String) -> Comment.ID? {
        guard let text = text.meaningful else { return nil }

        let comment = Comment(on: subject, text: text)
        comments.append(comment)
        sortComments()
        return comment.id
    }

    @discardableResult
    public mutating func comment(on passage: Passage, saying text: String) -> Comment.ID? {
        comment(on: .lines(passage), saying: text)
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

    /// Undoes removing a comment.
    public mutating func putBack(_ comment: Comment) {
        comments.append(comment)
        sortComments()
    }

    private var commentTexts: [Comment.ID: String] {
        Dictionary(comments.map { ($0.id, $0.text) }, uniquingKeysWith: { first, _ in first })
    }

    /// - Parameter review: GitHub's number of the review they went with.
    public mutating func markAsPosted(_ comments: [Comment], with review: Int? = nil) {
        let current = commentTexts
        for comment in comments {
            if let text = current[comment.id], text != comment.text { continue }
            posted.insert(comment.id)
            postedWith[comment.id] = review
        }
    }

    /// An older app may have changed the same comment. Keep both texts, each with its own posting history.
    package func adding(_ other: Review) -> Review {
        var review = self
        let known = commentTexts
        for comment in other.comments {
            let id: Comment.ID
            if let text = known[comment.id], text != comment.text {
                let copy = Comment(on: comment.subject, text: comment.text)
                review.comments.append(copy)
                id = copy.id
            } else {
                if known[comment.id] == nil { review.comments.append(comment) }
                id = comment.id
            }
            if other.posted.contains(comment.id) {
                review.posted.insert(id)
                if let number = other.postedWith[comment.id] { review.postedWith[id] = number }
                if let copy = other.copies[comment.id] { review.copies[id] = copy }
            }
        }
        review.sortComments()
        review.viewed.formUnion(other.viewed)
        return review
    }

    /// Finds the posted comments in what GitHub has, and remembers which is which. So they are
    /// known again when someone changes their words there, or their lines move.
    public mutating func recognize(in conversation: Conversation) {
        let new = comments.filter { posted.contains($0.id) && copies[$0.id] == nil }
        guard !new.isEmpty else { return }
        let found = PostedCopy.all(in: conversation)

        for clue in PostedCopy.Clue.allCases {
            for comment in new where copies[comment.id] == nil {
                copies[comment.id] = found.first { copy in
                    (!copy.isForOne || !copies.values.contains(copy.id))
                        && copy.fits(comment, by: clue, review: postedWith[comment.id], reader: conversation.reader)
                }?.id
            }
        }
    }

    /// Takes what doesn't depend on the commits, such as the title, which may have been edited since.
    public mutating func refresh(from latest: PullRequest) {
        guard latest.head.revision == pullRequest.head.revision else { return }
        pullRequest = PullRequest(
            link: pullRequest.link, title: latest.title, author: latest.author, base: pullRequest.base, head: pullRequest.head,
            files: pullRequest.files, changedFileCount: pullRequest.changedFileCount,
            description: latest.description, state: latest.state
        )
    }

    public mutating func reopen(at date: Date = .now) {
        openedAt = date
    }

    public mutating func mark(_ paths: Set<String>, asViewed isViewed: Bool) {
        if isViewed { viewed.formUnion(paths) } else { viewed.subtract(paths) }
    }

    /// Moves on to the revision a second pass looked at, keeping the comments whose code is
    /// still there. The others were dealt with, or need to be written again. What was said about a
    /// file or the whole pull request stays while there is such a file. A file stays viewed
    /// only if the author left it as it was.
    public mutating func moveOn(from secondPass: SecondPass) {
        viewed = viewed.filter { path in
            pullRequest.file(at: path).map { $0 == secondPass.pullRequest.file(at: path) } ?? false
        }
        pullRequest = secondPass.pullRequest
        comments = comments.compactMap { comment -> Comment? in
            guard let subject = secondPass.subject(of: comment) else { return nil }

            var comment = comment
            comment.subject = subject
            return comment
        }
        sortComments()
    }
}

extension Review {
    public func number(of comment: Comment) -> Int {
        (comments.firstIndex { $0.id == comment.id } ?? comments.count) + 1
    }

    /// The number a new comment on this would get.
    public func number(forNew subject: Comment.Subject) -> Int {
        var review = self
        let comment = Comment(on: subject, text: "")
        review.comments.append(comment)
        review.sortComments()
        return review.number(of: comment)
    }

    /// About a file or some of its lines.
    public func comments(in file: ChangedFile) -> [Comment] {
        comments.filter { $0.subject.path == file.path }
    }

    /// About no file in particular.
    public var commentsOnTheWhole: [Comment] { comments.filter { $0.subject == .pullRequest } }

    /// The comment written under a line, or else the last one that is about it.
    ///
    /// - Parameter hidden: Those that aren't shown.
    public func comment(on position: LinePosition, in path: String, leavingOut hidden: Set<Comment.ID> = []) -> Comment? {
        let comments = comments.filter { $0.subject.path == path && !hidden.contains($0.id) }
        return comments.first { $0.passage?.lastPosition == position }
            ?? comments.last { $0.passage?.contains(position) == true }
    }

    /// The posted comments that GitHub's copy shows in the same place, so that nobody has to read
    /// them twice. The others only show if revbud shows its own.
    ///
    /// - Parameter underLines: Whether what was said on GitHub is shown in the diff.
    public func comments(shownIn conversation: Conversation, underLines: Bool = true) -> Set<Comment.ID> {
        guard !copies.isEmpty else { return [] }
        let discussions = Dictionary(conversation.discussions.map { ($0.id, $0) }) { first, _ in first }

        return Set(comments.filter { comment in
            guard let copy = copies[comment.id] else { return false }
            return switch comment.subject {
            case .lines(let passage):
                discussions[copy].map { underLines && !$0.isOutdated && $0.path == passage.path && $0.position == passage.lastPosition } ?? false
            case .pullRequest: conversation.messages.contains { $0.id == copy }
            // It went in the review's text, which isn't in the diff.
            case .file: false
            }
        }.map(\.id))
    }

    /// The comment that a discussion on GitHub started with, if it is from this review.
    public func comment(startingWith discussion: Discussion) -> Comment? {
        comments.first { copies[$0.id] == discussion.id }
    }

    public func hasViewed(_ file: ChangedFile) -> Bool { viewed.contains(file.path) }

    private mutating func sortComments() {
        let place = ReadingOrder(of: pullRequest, in: Set(comments.compactMap(\.subject.path)))
        comments = comments
            .enumerated()
            .map { (comment: $1, place: place(of: $1.subject) + [$0]) }
            .sorted { $0.place.lexicographicallyPrecedes($1.place) }
            .map(\.comment)
    }
}

/// Turns a subject into its place in the pull request: file, then last line.
private struct ReadingOrder {
    private let places: [String: [LinePosition: Int]]
    private let files: [String: Int]

    /// - Parameter paths: The files whose lines matter. Those of the others are not looked at.
    init(of pullRequest: PullRequest, in paths: Set<String>) {
        files = Dictionary(
            pullRequest.files.enumerated().map { ($1.path, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        places = Dictionary(
            pullRequest.files.lazy.filter { paths.contains($0.path) }.map { file in
                let lines = file.hunks.flatMap(\.lines).enumerated().map { ($1.id, $0) }
                return (file.path, Dictionary(lines, uniquingKeysWith: { first, _ in first }))
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    func callAsFunction(of subject: Comment.Subject) -> [Int] {
        switch subject {
        case .pullRequest: [-1]
        case .file(let path): [files[path] ?? .max, -1]
        case .lines(let passage): [files[passage.path] ?? .max] + place(of: passage.lastPosition, in: passage.path)
        }
    }

    /// A line the diff leaves out comes after the last one before it that the diff has.
    private func place(of position: LinePosition, in path: String) -> [Int] {
        let places = places[path] ?? [:]
        if let place = places[position] { return [place, 0] }
        guard case .new(let number) = position else { return [.max, 0] }

        let before = places.compactMap { line, place in
            if case .new(let other) = line, other < number { place } else { nil }
        }.max()
        return [before ?? -1, number]
    }
}

private extension String {
    /// The trimmed text, or `nil` when there is nothing to say.
    var meaningful: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
