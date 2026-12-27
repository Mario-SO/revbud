import PullRequests

/// Where reviews are kept between launches.
public protocol ReviewLibrary: Sendable {
    /// Every saved review, most recently opened first.
    func reviews() async -> [Review]
    func save(_ review: Review) async throws
    func remove(_ id: Review.ID) async throws
}
