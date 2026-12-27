/// A pull request exactly as it stood at one revision.
///
/// It is a snapshot. When the author pushes, a new `PullRequest` is fetched and compared
/// with this one, which stays as it was.
public struct PullRequest: Hashable, Codable, Sendable {
    public let link: PullRequestLink
    public let title: String
    public let author: String
    public let base: Branch
    public let head: Branch
    public let files: [ChangedFile]

    /// How many files GitHub says changed. It can be more than it was willing to list.
    public let changedFileCount: Int

    public init(
        link: PullRequestLink,
        title: String,
        author: String,
        base: Branch,
        head: Branch,
        files: [ChangedFile],
        changedFileCount: Int? = nil
    ) {
        self.link = link
        self.title = title
        self.author = author
        self.base = base
        self.head = head
        self.files = files
        self.changedFileCount = changedFileCount ?? files.count
    }
}

extension PullRequest {
    public var additions: Int { files.reduce(0) { $0 + $1.additions } }

    public var deletions: Int { files.reduce(0) { $0 + $1.deletions } }

    /// Files that GitHub counted but did not send. Never let a partial review look complete.
    public var missingFileCount: Int { max(0, changedFileCount - files.count) }

    public func file(at path: String) -> ChangedFile? {
        files.first { $0.path == path }
    }

    /// Finds a file that may have been renamed since it was last seen at `path`.
    public func file(knownAs path: String) -> ChangedFile? {
        file(at: path) ?? files.first { $0.previousPath == path }
    }
}

public struct Branch: Hashable, Codable, Sendable {
    public let name: String
    public let revision: Revision

    public init(name: String, revision: Revision) {
        self.name = name
        self.revision = revision
    }
}

/// A commit, named by its full SHA.
public struct Revision: Hashable, Codable, Sendable, CustomStringConvertible {
    public let sha: String

    public init(_ sha: String) {
        self.sha = sha
    }

    public var description: String { String(sha.prefix(7)) }
}
