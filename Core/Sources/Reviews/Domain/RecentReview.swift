import Foundation
import PullRequests

/// What a list says about a saved review. The review itself is read when it is opened.
public struct RecentReview: Hashable, Sendable, Identifiable {
    public let id: Review.ID
    public let title: String
    public let author: String
    public let commentCount: Int
    public let openedAt: Date

    public init(_ review: Review) {
        id = review.id
        title = review.pullRequest.title
        author = review.pullRequest.author
        commentCount = review.comments.count
        openedAt = review.openedAt
    }
}
