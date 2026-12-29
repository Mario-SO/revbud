import Foundation
import PullRequests

/// The parts of GitHub's JSON that are used, and how they become domain values.

struct PullRequestResponse: Decodable {
    struct Repository: Decodable {
        let visibility: String?
    }

    struct Branch: Decodable {
        let ref: String
        let sha: String
        var repo: Repository?
    }

    struct User: Decodable {
        let login: String
        let type: String?
        var avatarUrl: String?
    }

    let title: String
    let user: User?
    let base: Branch
    let head: Branch
    let changedFiles: Int
    let additions: Int
    let deletions: Int
    let body: String?
    let state: String?
    let draft: Bool?
    let merged: Bool?
    /// How many messages are under it, and how many are on its code. Not known for every answer.
    var comments: Int?
    var reviewComments: Int?

    /// Whether everyone can see it, and not only the members of an organization.
    var isPublic: Bool { base.repo?.visibility == "public" }

    /// Whether these files are all there is, line by line.
    func addsUp(to files: [ChangedFile]) -> Bool {
        var (added, removed) = (0, 0)
        for line in files.lazy.flatMap(\.hunks).flatMap(\.lines) {
            if line.kind == .added { added += 1 } else if line.kind == .removed { removed += 1 }
        }
        return files.count == changedFiles && added == additions && removed == deletions
    }

    func pullRequest(at link: PullRequestLink, files: [ChangedFile]) -> PullRequest {
        PullRequest(
            link: link,
            title: title,
            author: user?.login ?? "ghost",
            base: .init(name: base.ref, revision: Revision(base.sha)),
            head: .init(name: head.ref, revision: Revision(head.sha)),
            files: files,
            changedFileCount: changedFiles,
            description: body ?? "",
            state: merged == true ? .merged : state == "closed" ? .closed : draft == true ? .draft : .open
        )
    }
}

/// The same as `PullRequestResponse`, the way GitHub answers a question.
struct PullRequestAnswer: Decodable {
    struct Repository: Decodable {
        let visibility: String
        let pullRequest: PullRequest?
    }

    struct Author: Decodable {
        let __typename: String
        let login: String
    }

    struct PullRequest: Decodable {
        let title: String
        let body: String
        let state: String
        let isDraft: Bool
        let changedFiles: Int
        let additions: Int
        let deletions: Int
        let author: Author?
        let baseRefName: String
        let baseRefOid: String
        let headRefName: String
        let headRefOid: String
    }

    let repository: Repository?

    var response: PullRequestResponse? {
        guard let repository, let found = repository.pullRequest else { return nil }
        return PullRequestResponse(
            title: found.title, user: found.author?.user,
            base: .init(ref: found.baseRefName, sha: found.baseRefOid, repo: .init(visibility: repository.visibility.lowercased())),
            head: .init(ref: found.headRefName, sha: found.headRefOid),
            changedFiles: found.changedFiles, additions: found.additions, deletions: found.deletions, body: found.body,
            state: found.state == "OPEN" ? "open" : "closed", draft: found.isDraft, merged: found.state == "MERGED"
        )
    }
}

private extension PullRequestAnswer.Author {
    /// Everywhere else GitHub marks bots by their name, and calls its own just Copilot.
    var user: PullRequestResponse.User {
        let name = __typename != "Bot" ? login : login == "copilot-swe-agent" ? "Copilot" : "\(login)[bot]"
        return PullRequestResponse.User(login: name, type: __typename)
    }
}

struct DeviceCodeResponse: Decodable {
    let deviceCode: String
    let userCode: String
    let verificationUri: URL
    let expiresIn: Int
    let interval: Int
}

/// GitHub answers with status 200 even while it is still waiting, and says so in `error`.
struct TokenResponse: Decodable {
    let accessToken: String?
    let expiresIn: Int?
    let refreshToken: String?
    let error: String?
    let interval: Int?
}

struct FileResponse: Decodable {
    let filename: String
    let previousFilename: String?
    let status: String
    let additions: Int
    let deletions: Int
    let patch: String?

    var changedFile: ChangedFile {
        ChangedFile(
            path: filename,
            previousPath: previousFilename,
            change: ChangedFile.Change(rawValue: status) ?? .modified,
            additions: additions,
            deletions: deletions,
            content: content
        )
    }

    /// Trusts a patch only when it holds as many changes as GitHub says the file has.
    private var content: ChangedFile.Content {
        guard let hunks = patch.flatMap(UnifiedPatch.hunks(in:)) else { return .unavailable }

        let lines = hunks.flatMap(\.lines)
        let isWhole = lines.count { $0.kind == .added } == additions
            && lines.count { $0.kind == .removed } == deletions

        return isWhole ? .hunks(hunks) : .unavailable
    }
}
