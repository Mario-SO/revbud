/// One file in a pull request, and what happened to it.
public struct ChangedFile: Hashable, Codable, Sendable, Identifiable {
    public enum Change: String, Codable, Sendable {
        case added, modified, removed, renamed
    }

    public enum Content: Hashable, Codable, Sendable {
        case hunks([Hunk])
        /// Binary, too large, or a rename with no edits: GitHub sent no usable patch.
        case unavailable
    }

    public let path: String
    public let previousPath: String?
    public let change: Change
    public let additions: Int
    public let deletions: Int
    public let content: Content
    /// How long the file is now, once someone looked beyond its diff.
    public let lineCount: Int?

    public init(
        path: String,
        previousPath: String? = nil,
        change: Change = .modified,
        additions: Int,
        deletions: Int,
        content: Content,
        lineCount: Int? = nil
    ) {
        self.path = path
        self.previousPath = previousPath
        self.change = change
        self.additions = additions
        self.deletions = deletions
        self.content = content
        self.lineCount = lineCount
    }

    public var id: String { path }
}

extension ChangedFile {
    public var name: String {
        String(path[(path.lastIndex(of: "/").map(path.index(after:)) ?? path.startIndex)...])
    }

    /// The folder the file is in, or `nil` at the top level.
    public var folder: String? {
        path.lastIndex(of: "/").map { String(path[..<$0]) }
    }

    public var fileExtension: String? {
        name.lastIndex(of: ".").map { name[name.index(after: $0)...].lowercased() }
    }

    public var hunks: [Hunk] {
        switch content {
        case .hunks(let hunks): hunks
        case .unavailable: []
        }
    }
}
