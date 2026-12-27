import PullRequests

/// The files of a pull request in their folders.
///
/// Nothing is sorted. The order is the diff's, so that going down the list is going down the
/// diff. A folder with nothing in it but another folder is joined with it: `src/api/v2`.
public struct FileTree: Hashable, Sendable {
    public struct Folder: Hashable, Sendable, Identifiable {
        /// The whole path, without a slash at the end.
        public let path: String
        /// The part of the path below the folder it is in.
        public let name: String
        public let depth: Int
        /// Every file below it, however deep.
        public let filePaths: [String]
        public let additions: Int
        public let deletions: Int

        public var id: String { path }
    }

    /// One line of the list.
    public enum Row: Hashable, Sendable, Identifiable {
        case folder(Folder, isOpen: Bool)
        case file(ChangedFile, depth: Int)

        /// A path is a file or a folder, never both, except when a commit turns one into the
        /// other. The slash keeps those apart.
        public var id: String {
            switch self {
            case .folder(let folder, _): folder.path + "/"
            case .file(let file, _): file.path
            }
        }

        public var depth: Int {
            switch self {
            case .folder(let folder, _): folder.depth
            case .file(_, let depth): depth
            }
        }
    }

    private let nodes: [Node]

    public init(_ files: [ChangedFile]) {
        let root = Branch(name: "")
        for file in files { root.add(file) }
        nodes = root.nodes(in: "", depth: 0)
    }
}

extension FileTree {
    /// Everything that is not inside a closed folder, from top to bottom.
    public func rows(closed: Set<String> = []) -> [Row] {
        var rows: [Row] = []
        for node in nodes { node.append(to: &rows, closed: closed) }
        return rows
    }

    /// Every folder's path, for closing them all.
    public var folders: Set<String> {
        Set(rows().compactMap { row in
            if case .folder(let folder, _) = row { folder.path } else { nil }
        })
    }
}

extension [FileTree.Row] {
    /// The row to point at for a file: its own, or the closed folder it is in.
    public func row(for path: String) -> FileTree.Row? {
        first { row in
            switch row {
            case .file(let file, _): file.path == path
            case .folder(let folder, let isOpen): !isOpen && folder.filePaths.contains(path)
            }
        }
    }
}

extension [ChangedFile] {
    /// The files with every word of `text` in their path. When there are none, those with its
    /// letters in that order, so `fsb` finds `FileSidebar.swift`.
    public func found(by text: String) -> [ChangedFile] {
        let words = text.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return self }

        let paths = map { $0.path.lowercased() }
        let exact = indices.filter { index in words.allSatisfy { paths[index].contains($0) } }
        if !exact.isEmpty { return exact.map { self[$0] } }

        let letters = words.joined()
        return indices.filter { paths[$0].hasInOrder(letters) }.map { self[$0] }
    }
}

private extension String {
    func hasInOrder(_ letters: String) -> Bool {
        var rest = letters[...]
        for character in self where character == rest.first { rest.removeFirst() }
        return rest.isEmpty
    }
}

// MARK: - Building

private indirect enum Node: Hashable, Sendable {
    case folder(FileTree.Folder, [Node])
    case file(ChangedFile, depth: Int)

    func append(to rows: inout [FileTree.Row], closed: Set<String>) {
        switch self {
        case .file(let file, let depth):
            rows.append(.file(file, depth: depth))
        case .folder(let folder, let nodes):
            let isOpen = !closed.contains(folder.path)
            rows.append(.folder(folder, isOpen: isOpen))
            if isOpen { for node in nodes { node.append(to: &rows, closed: closed) } }
        }
    }
}

/// A folder while files are still being put in it.
private final class Branch {
    private enum Child {
        case folder(Branch)
        case file(ChangedFile)
    }

    private let name: String
    private var children: [Child] = []
    private var folders: [Substring: Branch] = [:]
    private var files: [ChangedFile] = []

    init(name: String) {
        self.name = name
    }

    func add(_ file: ChangedFile) {
        var branch = self
        branch.files.append(file)
        for name in file.path.split(separator: "/").dropLast() {
            branch = branch.folder(named: name)
            branch.files.append(file)
        }
        branch.children.append(.file(file))
    }

    /// Files of one folder come together from GitHub. If they ever don't, they join the first.
    private func folder(named name: Substring) -> Branch {
        if let folder = folders[name] { return folder }
        let folder = Branch(name: String(name))
        folders[name] = folder
        children.append(.folder(folder))
        return folder
    }

    func nodes(in path: String, depth: Int) -> [Node] {
        children.map { child in
            switch child {
            case .file(let file): .file(file, depth: depth)
            case .folder(let folder): folder.node(named: folder.name, in: path, depth: depth)
            }
        }
    }

    private func node(named name: String, in parent: String, depth: Int) -> Node {
        if children.count == 1, case .folder(let only) = children[0] {
            return only.node(named: name + "/" + only.name, in: parent, depth: depth)
        }

        let path = parent.isEmpty ? name : parent + "/" + name
        let folder = FileTree.Folder(
            path: path,
            name: name,
            depth: depth,
            filePaths: files.map(\.path),
            additions: files.reduce(0) { $0 + $1.additions },
            deletions: files.reduce(0) { $0 + $1.deletions }
        )
        return .folder(folder, nodes(in: path, depth: depth + 1))
    }
}
