import Foundation

/// Puts a review where the author of the pull request sees it.
public protocol ReviewPoster: Sendable {
    /// All of it or nothing. Returns where it can be read.
    func post(_ review: ReviewToPost) async throws(PostingProblem) -> URL
}

public enum PostingProblem: Error, Hashable, Sendable {
    case notSignedIn
    /// The account can read the repository, and that is all.
    case mayNotWrite
    case offline
    /// GitHub has a reason of its own, such as approving one's own pull request.
    case refused(String)
    /// There was no answer, so it may have been posted all the same.
    case unanswered
}
