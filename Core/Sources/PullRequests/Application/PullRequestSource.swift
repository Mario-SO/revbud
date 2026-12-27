import Foundation

/// Wherever pull requests come from. GitHub is one answer; a test fixture is another.
public protocol PullRequestSource: Sendable {
    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest
}

/// Why a pull request could not be opened, in terms a person can act on.
public enum PullRequestProblem: Error, Hashable, Sendable {
    /// GitHub answers the same way for a wrong link and for one you may not see.
    case notFound
    case rateLimited(until: Date?)
    case offline
    /// The pull request kept changing while it was being read.
    case changedWhileReading
    case unexpected(String)
}
