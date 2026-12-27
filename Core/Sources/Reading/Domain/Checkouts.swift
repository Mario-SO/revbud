import Foundation
import PullRequests

/// Where each project is on this computer.
public struct Checkouts: Hashable, Sendable {
    private var folders: [String: String]

    public init() { folders = [:] }

    /// A whole path. GitHub doesn't tell `Acme/App` from `acme/app`.
    public subscript(repository: String) -> String? {
        get { folders[repository.lowercased()] }
        set { folders[repository.lowercased()] = newValue }
    }

    public var repositories: [String] { folders.keys.sorted() }

    /// Where a file of the pull request is. Nil without a folder, and for a path that would lead
    /// out of it.
    public func file(_ path: String, of repository: String) -> String? {
        guard let folder = self[repository], !path.split(separator: "/").contains("..") else { return nil }
        return (folder.hasSuffix("/") ? folder : folder + "/") + path
    }

    /// Whether a Git configuration has the repository among its remotes, whatever they are called.
    public static func isCheckout(_ gitConfig: String, of repository: String) -> Bool {
        let addresses = gitConfig.lowercased().matches(of: /(?m)^\s*url\s*=\s*(\S+?)(?:\.git)?\/?\s*$/).map(\.1)
        return addresses.contains { $0.hasSuffix("/" + repository.lowercased()) || $0.hasSuffix(":" + repository.lowercased()) }
    }
}

extension Checkouts: RawRepresentable {
    public init?(rawValue: String) {
        guard let folders = try? JSONDecoder().decode([String: String].self, from: Data(rawValue.utf8)) else { return nil }
        self.folders = folders
    }

    public var rawValue: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(folders)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
