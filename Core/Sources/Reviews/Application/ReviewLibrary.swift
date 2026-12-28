import PullRequests

/// Where reviews are kept between launches.
public protocol ReviewLibrary: Sendable {
    /// Every saved review, most recently opened first.
    func reviews() async -> [RecentReview]
    /// All of a saved review, or `nil` if there is none that can be read.
    func review(_ id: Review.ID) async -> Review?
    func save(_ review: Review) async throws
    func remove(_ id: Review.ID) async throws
}
