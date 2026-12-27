/// The files and folders someone hid by pointing at them.
///
/// They belong to one repository, because a path means nothing in another. Every pull request of
/// that repository leaves them out, so nobody has to hide the same folder twice.
public struct HiddenPaths: Hashable, Codable, Sendable {
    /// By repository. A folder ends in a slash, so a file with its name is not meant.
    private var paths: [String: Set<String>] = [:]

    public init() {}

    public var repositories: [String] { paths.keys.sorted() }

    /// In the order of their names.
    public subscript(repository: String) -> [String] { paths[Self.key(repository), default: []].sorted() }

    public mutating func hide(_ path: String, in repository: String) {
        paths[Self.key(repository), default: []].insert(path)
    }

    public mutating func stopHiding(_ path: String, in repository: String) {
        let key = Self.key(repository)
        paths[key]?.remove(path)
        if paths[key]?.isEmpty == true { paths[key] = nil }
    }

    /// What hides a file or a folder: itself, or the outermost hidden folder it is in.
    public func reason(for path: String, in repository: String) -> String? {
        guard let hidden = paths[Self.key(repository)] else { return nil }

        let folders = path.indices.lazy.filter { path[$0] == "/" }.map { String(path[...$0]) }
        return folders.first(where: hidden.contains) ?? (hidden.contains(path) ? path : nil)
    }

    /// GitHub doesn't tell `Acme/Relay` from `acme/relay`, and links are written both ways.
    private static func key(_ repository: String) -> String { repository.lowercased() }
}
