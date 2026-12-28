/// Answers with the sample, and with nothing else.
public struct SampleSource: PullRequestSource {
    public init() {}

    public func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest { SamplePullRequest.pullRequest }

    public func text(of path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> String? { nil }

    public func conversation(on pullRequest: PullRequest) async throws(PullRequestProblem) -> Conversation { throw .notFound }
}
