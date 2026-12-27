import Foundation
import PullRequests

/// Asks GitHub for both lists in one request.
public struct GitHubWaitingList: WaitingListSource {
    private let api: GitHubAPI

    public init(account: GitHubAccount) {
        self.init(session: .withoutTraces, account: account)
    }

    init(session: URLSession, account: GitHubAccount) {
        api = GitHubAPI(session: session, account: account)
    }

    public func waitingList() async throws(PullRequestProblem) -> WaitingList {
        let answer = try await api.ask(WaitingListResponse.self, """
            query {
              toReview: search(query: "is:open is:pr archived:false review-requested:@me sort:updated-desc", type: ISSUE, first: 30) { ...rows }
              opened: search(query: "is:open is:pr archived:false author:@me sort:updated-desc", type: ISSUE, first: 30) { ...rows }
            }
            fragment rows on SearchResultItemConnection {
              nodes { ... on PullRequest {
                number title isDraft updatedAt additions deletions reviewDecision
                author { login } repository { name owner { login } }
                commits(last: 1) { nodes { commit { statusCheckRollup { state } } } }
              } }
            }
            """)
        // Someone can be asked to review what they opened, through a team.
        let toReview = answer.toReview.nodes.compactMap(\.pullRequest)
        let links = Set(toReview.map(\.link))
        return WaitingList(toReview: toReview, opened: answer.opened.nodes.compactMap(\.pullRequest).filter { !links.contains($0.link) })
    }
}

private struct WaitingListResponse: Decodable, Sendable {
    struct Row: Decodable, Sendable {
        struct Repository: Decodable, Sendable {
            let name: String
            let owner: Owner
        }
        struct Owner: Decodable, Sendable { let login: String }
        struct Commit: Decodable, Sendable { let commit: Head? }
        struct Head: Decodable, Sendable { let statusCheckRollup: Rollup? }
        struct Rollup: Decodable, Sendable { let state: String }

        // Everything can be missing: GitHub leaves out what it won't show.
        let number: Int?
        let title: String?
        let isDraft: Bool?
        let updatedAt: Date?
        let additions: Int?
        let deletions: Int?
        let reviewDecision: String?
        let author: Owner?
        let repository: Repository?
        let commits: List<Commit?>?

        var pullRequest: WaitingPullRequest? {
            guard let number, let title, let repository, let updatedAt else { return nil }

            return WaitingPullRequest(
                link: PullRequestLink(owner: repository.owner.login, repository: repository.name, number: number),
                title: title, author: author?.login ?? "ghost", updatedAt: updatedAt, isDraft: isDraft ?? false,
                additions: additions ?? 0, deletions: deletions ?? 0,
                decision: decision, checks: checks
            )
        }

        private var decision: WaitingPullRequest.Decision? {
            switch reviewDecision {
            case "APPROVED": .approved
            case "CHANGES_REQUESTED": .changesRequested
            case "REVIEW_REQUIRED": .needsReview
            default: nil
            }
        }

        private var checks: Check.State? {
            switch commits?.nodes.first??.commit?.statusCheckRollup?.state {
            case "SUCCESS": .passed
            case "PENDING", "EXPECTED": .running
            case "FAILURE", "ERROR": .failed
            default: nil
            }
        }
    }

    let toReview: List<Row>
    let opened: List<Row>
}
