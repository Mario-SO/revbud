import Foundation

/// Wherever pull requests come from. GitHub is one answer; a test fixture is another.
public protocol PullRequestSource: Sendable {
    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest
    /// Reads it again for someone who has an earlier version. What didn't change since can be
    /// taken from that one.
    func pullRequest(at link: PullRequestLink, knowing earlier: PullRequest?) async throws(PullRequestProblem) -> PullRequest
    /// A whole file as it is at the head of a pull request, or `nil` when it isn't text.
    func text(of path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> String?
    func conversation(on pullRequest: PullRequest) async throws(PullRequestProblem) -> Conversation
}

extension PullRequestSource {
    public func pullRequest(at link: PullRequestLink, knowing _: PullRequest?) async throws(PullRequestProblem) -> PullRequest {
        try await pullRequest(at: link)
    }
}

/// Why a pull request could not be opened, in terms a person can act on.
public enum PullRequestProblem: Error, Hashable, Sendable {
    /// GitHub answers the same way for a wrong link and for one you may not see.
    case notFound
    /// GitHub knows who is asking and says no, usually because an organization has to approve it.
    case forbidden
    case rateLimited(until: Date?)
    case offline
    case signInExpired
    /// The pull request kept changing while it was being read.
    case changedWhileReading
    case unexpected(String)

    /// Whether connecting an account, or a different one, could help.
    public var isAboutAccess: Bool { [.notFound, .forbidden, .signInExpired].contains(self) }
}
