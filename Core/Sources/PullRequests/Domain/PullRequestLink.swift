import Foundation

/// What a person pastes, reduced to the parts that identify one pull request.
public struct PullRequestLink: Hashable, Codable, Sendable {
    public let owner: String
    public let repository: String
    public let number: Int

    public init(owner: String, repository: String, number: Int) {
        self.owner = owner
        self.repository = repository
        self.number = number
    }
}

/// GitHub doesn't tell `Acme/App` from `acme/app`, so these are the same pull request.
extension PullRequestLink {
    public static func == (one: Self, other: Self) -> Bool { one.key == other.key }

    public func hash(into hasher: inout Hasher) { hasher.combine(key) }

    private var key: String { description.lowercased() }
}

extension PullRequestLink {
    /// Reads `https://github.com/owner/repository/pull/7`, with or without the scheme or a
    /// trailing `/files`, and the short form `owner/repository#7`.
    public init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if let short = text.wholeMatch(of: /([\w.-]+)\/([\w.-]+)#(\d+)/.asciiOnlyWordCharacters()) {
            self.init(owner: short.1, repository: short.2, number: short.3)
        } else {
            self.init(address: text)
        }
    }

    private init?(address: String) {
        let hasScheme = address.contains("://")

        guard
            let url = URLComponents(string: hasScheme ? address : "https://\(address)"),
            url.scheme == "https" || url.scheme == "http",
            url.host == "github.com" || url.host == "www.github.com",
            url.user == nil, url.port == nil,
            let match = url.path.prefixMatch(
                of: /\/([\w.-]+)\/([\w.-]+)\/pull\/(\d+)(?:\/|$)/.asciiOnlyWordCharacters()
            )
        else { return nil }

        self.init(owner: match.1, repository: match.2, number: match.3)
    }

    private init?(owner: Substring, repository: Substring, number: Substring) {
        let isTraversal = [owner, repository].contains { $0 == "." || $0 == ".." }

        guard let number = Int(number), number > 0, !isTraversal else { return nil }

        self.init(owner: String(owner), repository: String(repository), number: number)
    }
}

extension PullRequestLink: CustomStringConvertible {
    public var repositoryName: String { "\(owner)/\(repository)" }

    public var description: String { "\(repositoryName) #\(number)" }

    public var url: URL {
        URL(string: "https://github.com/\(repositoryName)/pull/\(number)")!
    }
}
