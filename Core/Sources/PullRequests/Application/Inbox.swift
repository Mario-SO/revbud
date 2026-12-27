import Observation

/// Knows which pull requests are waiting. It takes an account to ask.
public protocol WaitingListSource: Sendable {
    func waitingList() async throws(PullRequestProblem) -> WaitingList
}

/// The pull requests waiting for the person, as they were when last asked.
@MainActor
@Observable
public final class Inbox {
    public private(set) var list: WaitingList?
    public private(set) var problem: PullRequestProblem?
    public private(set) var isAsking = false

    private let source: any WaitingListSource

    public init(source: any WaitingListSource) {
        self.source = source
    }

    /// Keeps the list from before while it asks, and when it gets no answer.
    public func ask() async {
        guard !isAsking else { return }
        isAsking = true
        defer { isAsking = false }

        do throws(PullRequestProblem) {
            list = try await source.waitingList()
            problem = nil
        } catch {
            problem = error
        }
    }

    /// For when nobody is signed in any more.
    public func clear() {
        list = nil
        problem = nil
    }
}
