import PullRequests


/// Keeps nothing, so the tour leaves no trace among the person's own reviews.
public struct ForgetfulLibrary: ReviewLibrary {
    public init() {}

    public func reviews() async -> [RecentReview] { [] }
    public func review(_ id: Review.ID) async -> Review? { nil }
    public func save(_ review: Review) async throws {}
    public func remove(_ id: Review.ID) async throws {}
}
