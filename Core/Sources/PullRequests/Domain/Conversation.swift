import Foundation

/// What was said about a pull request on GitHub, and what its checks found. It goes on while the
/// review is open, so it is never saved.
public struct Conversation: Hashable, Sendable {
    /// About the pull request as a whole, the oldest first.
    public let messages: [Message]
    /// About its code.
    public let discussions: [Discussion]
    /// Nil when revbud isn't allowed to see them.
    public let checks: [Check]?
    /// Who read it, by their name on GitHub. Nil without an account.
    public let reader: String?

    public init(messages: [Message] = [], discussions: [Discussion] = [], checks: [Check]? = [], reader: String? = nil) {
        self.messages = messages
        self.discussions = discussions
        self.checks = checks
        self.reader = reader
    }

    public func discussions(in file: ChangedFile) -> [Discussion] { discussions.filter { $0.path == file.path } }
}

/// Something one person, or a bot, wrote on GitHub.
public struct Message: Hashable, Sendable, Identifiable {
    public let id: String
    public let author: String
    public let isBot: Bool
    /// Where GitHub has the picture of who wrote it.
    public let picture: URL?
    /// In Markdown. Empty when someone only approved.
    public let text: String
    public let date: Date
    public let url: URL?
    /// Set when it came with a review.
    public let verdict: Verdict?
    /// GitHub's number of the review it is or came with.
    public let review: Int?

    public init(
        id: String, author: String, isBot: Bool = false, picture: URL? = nil, text: String, date: Date, url: URL? = nil,
        verdict: Verdict? = nil, review: Int? = nil
    ) {
        self.id = id
        self.author = author
        self.isBot = isBot
        self.picture = picture
        self.text = text
        self.date = date
        self.url = url
        self.verdict = verdict
        self.review = review
    }
}

/// What a review on GitHub comes to.
public enum Verdict: String, Hashable, Sendable, CaseIterable {
    case comment, approve, requestChanges
}

/// Messages about one place in the code.
public struct Discussion: Hashable, Sendable, Identifiable {
    public let path: String
    /// The line it is shown under. Nil when it is about the whole file.
    public let position: LinePosition?
    /// The line it was written under, on the commit that was there then.
    public let firstPosition: LinePosition?
    /// Whether its code has changed since, so that `position` is where it used to be.
    public let isOutdated: Bool
    public let isResolved: Bool
    /// Never empty.
    public let messages: [Message]

    public init?(
        path: String, position: LinePosition?, firstPosition: LinePosition? = nil,
        isOutdated: Bool = false, isResolved: Bool = false, messages: [Message]
    ) {
        guard !messages.isEmpty else { return nil }
        self.path = path
        self.position = position
        self.firstPosition = firstPosition ?? position
        self.isOutdated = isOutdated
        self.isResolved = isResolved
        self.messages = messages
    }

    public var id: String { messages[0].id }
}

/// Something that ran on the commit, such as the tests.
public struct Check: Hashable, Sendable {
    public enum State: Int, Hashable, Sendable, CaseIterable {
        // In the order people want to see them.
        case failed, needsAction, running, passed, skipped
    }

    public let name: String
    public let state: State
    /// What it says about itself, in a few words.
    public let detail: String?
    public let url: URL?

    public init(name: String, state: State, detail: String? = nil, url: URL? = nil) {
        self.name = name
        self.state = state
        self.detail = detail
        self.url = url
    }
}

extension [Check] {
    public func count(_ state: Check.State) -> Int { count { $0.state == state } }

    /// The one state that says most about them all.
    public var summary: Check.State? { map(\.state).min { $0.rawValue < $1.rawValue } }
}
