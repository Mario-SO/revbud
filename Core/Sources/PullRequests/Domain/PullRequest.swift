import Foundation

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

    /// What the author wrote about it, in Markdown. Nil in reviews saved before it was read.
    public let description: String?
    public let state: State?

    public enum State: String, Codable, Sendable {
        case open, draft, merged, closed
    }

    public init(
        link: PullRequestLink,
        title: String,
        author: String,
        base: Branch,
        head: Branch,
        files: [ChangedFile],
        changedFileCount: Int? = nil,
        description: String? = nil,
        state: State? = nil
    ) {
        self.link = link
        self.title = title
        self.author = author
        self.base = base
        self.head = head
        self.files = files
        self.changedFileCount = changedFileCount ?? files.count
        self.description = description
        self.state = state
    }
}

/// Files are nearly all there is to a pull request, and don't change until the person moves on to
/// a newer revision. So a library can keep them apart from the rest.
extension PullRequest {
    private enum CodingKeys: CodingKey {
        case link, title, author, base, head, files, changedFileCount, description, state
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        link = try values.decode(PullRequestLink.self, forKey: .link)
        title = try values.decode(String.self, forKey: .title)
        author = try values.decode(String.self, forKey: .author)
        base = try values.decode(Branch.self, forKey: .base)
        head = try values.decode(Branch.self, forKey: .head)
        files = try decoder.userInfo[.filesKeptApart] as? [ChangedFile] ?? values.decode([ChangedFile].self, forKey: .files)
        changedFileCount = try values.decode(Int.self, forKey: .changedFileCount)
        description = try values.decodeIfPresent(String.self, forKey: .description)
        state = try values.decodeIfPresent(State.self, forKey: .state)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(link, forKey: .link)
        try values.encode(title, forKey: .title)
        try values.encode(author, forKey: .author)
        try values.encode(base, forKey: .base)
        try values.encode(head, forKey: .head)
        if encoder.userInfo[.filesKeptApart] == nil { try values.encode(files, forKey: .files) }
        try values.encode(changedFileCount, forKey: .changedFileCount)
        try values.encodeIfPresent(description, forKey: .description)
        try values.encodeIfPresent(state, forKey: .state)
    }
}

extension CodingUserInfoKey {
    /// Set to a `[ChangedFile]`. A pull request is then written without its files, and read with
    /// these, whatever files it was written with.
    public static let filesKeptApart = CodingUserInfoKey(rawValue: "filesKeptApart")!
}

extension PullRequest {
    /// Where GitHub has the picture of its author. There is none for a bot.
    public var authorPicture: URL? {
        author.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") } ? URL(string: "https://github.com/\(author).png?size=64") : nil
    }

    public var additions: Int { files.reduce(0) { $0 + $1.additions } }

    public var deletions: Int { files.reduce(0) { $0 + $1.deletions } }

    /// Files that GitHub counted but did not send. Never let a partial review look complete.
    public var missingFileCount: Int { max(0, changedFileCount - files.count) }

    /// The same pull request with its files shown in another way.
    public func showing(_ files: [ChangedFile]) -> PullRequest {
        PullRequest(
            link: link, title: title, author: author, base: base, head: head, files: files,
            changedFileCount: changedFileCount, description: description, state: state
        )
    }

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
