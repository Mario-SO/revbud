import Foundation
import PullRequests

/// The parts of GitHub's JSON that are used, and how they become domain values.

struct PullRequestResponse: Decodable {
    struct Branch: Decodable {
        let ref: String
        let sha: String
    }

    struct User: Decodable {
        let login: String
        let type: String?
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
