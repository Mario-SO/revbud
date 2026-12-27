import Foundation

/// An open pull request that someone is waiting on, as a list shows it.
public struct WaitingPullRequest: Hashable, Sendable, Identifiable {
    public enum Decision: Hashable, Sendable {
        case approved, changesRequested, needsReview
    }

    public let link: PullRequestLink
    public let title: String
    public let author: String
    public let updatedAt: Date
    public let isDraft: Bool
    public let additions: Int
    public let deletions: Int
    public let decision: Decision?
    /// Nil when it has none, or revbud isn't allowed to see them.
    public let checks: Check.State?

    public init(
        link: PullRequestLink, title: String, author: String, updatedAt: Date, isDraft: Bool = false,
        additions: Int = 0, deletions: Int = 0, decision: Decision? = nil, checks: Check.State? = nil
    ) {
        self.link = link
        self.title = title
        self.author = author
        self.updatedAt = updatedAt
        self.isDraft = isDraft
        self.additions = additions
        self.deletions = deletions
        self.decision = decision
        self.checks = checks
    }

    public var id: PullRequestLink { link }
}

/// The ones waiting for the person, and the ones the person is waiting on. Each is in one list.
public struct WaitingList: Hashable, Sendable {
    public let toReview: [WaitingPullRequest]
    public let opened: [WaitingPullRequest]

    public init(toReview: [WaitingPullRequest] = [], opened: [WaitingPullRequest] = []) {
        self.toReview = toReview
        self.opened = opened
    }

    public var isEmpty: Bool { toReview.isEmpty && opened.isEmpty }
}
