import Foundation
import PullRequests

/// Reads pull requests from GitHub's REST API. Public ones need no account.
public struct GitHubPullRequestSource: PullRequestSource {
    let api: GitHubAPI

    public init(account: GitHubAccount? = nil) {
        self.init(session: .withoutTraces, account: account)
    }

    init(session: URLSession, account: GitHubAccount? = nil) {
        api = GitHubAPI(session: session, account: account)
    }

    public func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest {
        let path = "repos/\(link.repositoryName)/pulls/\(link.number)"
        let response = try await api.get(PullRequestResponse.self, at: path)

        if let files = await filesFromDiff(of: response, in: link.repositoryName) {
            return response.pullRequest(at: link, files: files)
        }
        return try await listingFiles(of: response, at: path, link: link)
    }

    public func text(of path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> String? {
        let data = try await api.file(at: path, of: pullRequest.link.repositoryName, revision: pullRequest.head.revision.sha)
        // Git takes a file with a zero byte for binary, and so does everyone else.
        return data.contains(0) ? nil : String(data: data, encoding: .utf8)
    }

    /// The diff names both commits, so a push in the meantime can't slip into it. It is used only
    /// when it adds up to what the pull request says about itself.
    private func filesFromDiff(of response: PullRequestResponse, in repository: String) async -> [ChangedFile]? {
        guard
            let diff = try? await api.diff(of: repository, from: response.base.sha, to: response.head.sha),
            let files = UnifiedDiff.files(in: diff),
            files.count == response.changedFiles,
            files.reduce(0, { $0 + $1.additions }) == response.additions,
            files.reduce(0, { $0 + $1.deletions }) == response.deletions
        else { return nil }

        return files
    }

    /// The API's file list has no revision of its own, so the pull request is read again at the
    /// end to make sure every page came from the same one.
    private func listingFiles(
        of response: PullRequestResponse,
        at path: String,
        link: PullRequestLink
    ) async throws(PullRequestProblem) -> PullRequest {
        var before = response

        for _ in 1...2 {
            let files = try await files(at: "\(path)/files", expecting: before.changedFiles)

            let isOnePage = files.count <= Self.pageSize
            let after = isOnePage ? before : try await api.get(PullRequestResponse.self, at: path)

            if after.head.sha == before.head.sha, after.base.sha == before.base.sha {
                return before.pullRequest(at: link, files: files.map(\.changedFile))
            }
            before = after
        }

        throw .changedWhileReading
    }

    private func files(at path: String, expecting count: Int) async throws(PullRequestProblem) -> [FileResponse] {
        var files: [FileResponse] = []

        for page in 1...Self.pageLimit {
            let query = ["per_page": "\(Self.pageSize)", "page": "\(page)"]
            let next = try await api.get([FileResponse].self, at: path, query: query)
            files += next

            if next.count < Self.pageSize || files.count >= count { break }
        }

        return files
    }

    private static let pageSize = 100
    /// GitHub lists at most 3,000 files.
    private static let pageLimit = 30
}
