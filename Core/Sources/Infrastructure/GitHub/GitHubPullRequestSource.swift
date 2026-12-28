import Foundation
import PullRequests
import Synchronization

/// Reads pull requests from GitHub. Public ones need no account.
public struct GitHubPullRequestSource: PullRequestSource {
    let api: GitHubAPI
    let publicRepositories = PublicRepositories()
    let silences = Silences()

    public init(account: GitHubAccount? = nil) {
        self.init(session: .withoutTraces, account: account)
    }

    init(session: URLSession, account: GitHubAccount? = nil) {
        api = GitHubAPI(session: session, account: account)
    }

    public func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest {
        try await pullRequest(at: link, knowing: nil)
    }

    public func pullRequest(
        at link: PullRequestLink, knowing earlier: PullRequest?
    ) async throws(PullRequestProblem) -> PullRequest {
        let path = "repos/\(link.repositoryName)/pulls/\(link.number)"
        let response = if let short = try await shortResponse(about: link) { short } else {
            try await api.get(PullRequestResponse.self, at: path)
        }
        publicRepositories.note(link, isPublic: response.isPublic)
        silences.note(link, hasNoComments: response.comments == 0, hasNoNotes: response.reviewComments == 0)

        // The same two commits always have the same diff.
        if let earlier, earlier.link == link,
           earlier.base.revision.sha == response.base.sha, earlier.head.revision.sha == response.head.sha,
           response.addsUp(to: earlier.files) {
            return response.pullRequest(at: link, files: earlier.files)
        }
        if let files = await filesFromDiff(of: response, in: link.repositoryName) {
            return response.pullRequest(at: link, files: files)
        }
        return try await listingFiles(of: response, at: path, link: link)
    }

    /// With an account GitHub can be asked for the few things that are used, a tenth of what it
    /// sends otherwise. Nil when it won't answer that way, and then the other way tells why.
    private func shortResponse(about link: PullRequestLink) async throws(PullRequestProblem) -> PullRequestResponse? {
        guard await api.isSignedIn else { return nil }
        do throws(PullRequestProblem) {
            return try await api.ask(PullRequestAnswer.self, """
                query($owner: String!, $name: String!, $number: Int!) {
                  repository(owner: $owner, name: $name) { visibility pullRequest(number: $number) {
                    title body state isDraft changedFiles additions deletions author { __typename login }
                    baseRefName baseRefOid headRefName headRefOid
                  } }
                }
                """, about: ["owner": link.owner, "name": link.repository, "number": link.number], isAllNeeded: true).response
        } catch .signInExpired {
            throw .signInExpired
        } catch .offline {
            throw .offline
        } catch {
            return nil
        }
    }

    public func text(of path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> String? {
        let data = try await file(at: path, in: pullRequest)
        // Git takes a file with a zero byte for binary, and so does everyone else.
        return data.contains(0) ? nil : String(data: data, encoding: .utf8)
    }

    private func file(at path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> Data {
        var problem = PullRequestProblem.notFound
        for place in await api.places(isPublic: publicRepositories.contains(pullRequest.link)) {
            do throws(PullRequestProblem) {
                return try await api.file(
                    at: path, of: pullRequest.link.repositoryName, revision: pullRequest.head.revision.sha, in: place
                )
            } catch {
                problem = error
            }
        }
        throw problem
    }

    /// The diff names both commits, so a push in the meantime can't slip into it. It is used only
    /// when it adds up to what the pull request says about itself.
    private func filesFromDiff(of response: PullRequestResponse, in repository: String) async -> [ChangedFile]? {
        for place in await api.places(isPublic: response.isPublic) {
            guard
                let diff = try? await api.diff(of: repository, from: response.base.sha, to: response.head.sha, in: place),
                let files = UnifiedDiff.files(in: diff),
                response.addsUp(to: files)
            else { continue }
            return files
        }
        return nil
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

/// The repositories GitHub said everyone can see, since revbud was started. Any other may be private.
final class PublicRepositories: Sendable {
    private let names = Mutex<Set<String>>([])

    func contains(_ link: PullRequestLink) -> Bool { names.withLock { $0.contains(link.repositoryName.lowercased()) } }

    func note(_ link: PullRequestLink, isPublic: Bool) {
        let name = link.repositoryName.lowercased()
        names.withLock { if isPublic { _ = $0.insert(name) } else { $0.remove(name) } }
    }
}

/// Where GitHub just said that nobody wrote anything. Without an account every request counts, and
/// asking for an empty list is one. It holds for one reading right after: later someone may have.
final class Silences: Sendable {
    typealias Silence = (hasNoComments: Bool, hasNoNotes: Bool)

    private let heard = Mutex<[PullRequestLink: (silence: Silence, at: ContinuousClock.Instant)]>([:])

    func note(_ link: PullRequestLink, hasNoComments: Bool, hasNoNotes: Bool) {
        heard.withLock { $0[link] = ((hasNoComments, hasNoNotes), .now) }
    }

    func take(_ link: PullRequestLink) -> Silence {
        guard let last = heard.withLock({ $0.removeValue(forKey: link) }), last.at.duration(to: .now) < .seconds(10) else {
            return (false, false)
        }
        return last.silence
    }
}
