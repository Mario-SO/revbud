/// A pattern for paths, read the way `.gitignore` reads it: `*.snap`, `docs/`, `src/**/fixtures`.
///
/// Brackets mean themselves, unlike in Git, because folders are often called `[slug]`.
public struct GlobPattern: Hashable, Sendable {
    public enum Problem: Error, Hashable, Sendable {
        case empty
        case hidesEverything
        /// `!` brings files back in `.gitignore`. Here a pattern only hides.
        case bringsBack
    }

    private enum Segment: Hashable {
        /// `**`: any number of folders.
        case anyFolders
        case name(String)
        case wildcard([Character])
    }

    private let segments: [Segment]
    /// Ends in a slash, so a file with that name is not meant.
    private let isOnlyForFolders: Bool

    public init(_ text: some StringProtocol) throws(Problem) {
        let text = text.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed()
        let names = text.split(separator: "/").map(Array.init)

        guard !names.isEmpty else { throw .empty }
        guard text.first != "!" else { throw .bringsBack }
        guard !names.allSatisfy({ $0.allSatisfy { $0 == "*" } }) else { throw .hidesEverything }

        let segments = names.map { name -> Segment in
            if name == ["*", "*"] { return .anyFolders }
            return name.contains { $0 == "*" || $0 == "?" } ? .wildcard(name) : .name(String(name))
        }
        isOnlyForFolders = text.last == "/"

        // Without a slash before its end, a pattern can be about any folder's contents.
        let isAnchored = names.count > 1 || text.first == "/"
        self.segments = isAnchored ? segments : [.anyFolders] + segments
    }

    public func matches(_ path: String) -> Bool {
        matches(path.split(separator: "/"))
    }

    /// For testing one path against many patterns.
    func matches(_ path: [Substring]) -> Bool {
        matches(path[...], from: segments[...])
    }

    /// A pattern that runs out in the middle of a path has matched a folder, and with it
    /// everything inside.
    private func matches(_ path: ArraySlice<Substring>, from segments: ArraySlice<Segment>) -> Bool {
        guard let segment = segments.first else { return !(isOnlyForFolders && path.isEmpty) }
        guard let name = path.first else { return false }

        let rest = segments.dropFirst()
        switch segment {
        case .anyFolders where rest.isEmpty:
            return true
        case .anyFolders:
            return path.indices.contains { matches(path[$0...], from: rest) }
        case .name(let expected):
            return name == expected && matches(path.dropFirst(), from: rest)
        case .wildcard(let pattern):
            return Self.matches(Array(name), pattern) && matches(path.dropFirst(), from: rest)
        }
    }

    /// Goes back only to the last `*`, which is enough and keeps `*a*a*a*` from taking forever.
    private static func matches(_ name: [Character], _ pattern: [Character]) -> Bool {
        var place = 0, step = 0
        var lastStar: (place: Int, step: Int)?

        while place < name.count {
            if step < pattern.count, pattern[step] == "*" {
                lastStar = (place, step)
                step += 1
            } else if step < pattern.count, pattern[step] == "?" || pattern[step] == name[place] {
                place += 1
                step += 1
            } else if let star = lastStar {
                lastStar = (star.place + 1, star.step)
                place = star.place + 1
                step = star.step + 1
            } else {
                return false
            }
        }
        return pattern[step...].allSatisfy { $0 == "*" }
    }
}
