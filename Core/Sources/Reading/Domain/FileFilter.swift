import PullRequests

/// Which files a reader would rather not see.
public struct FileFilter: Hashable, Codable, Sendable {
    public var hiddenKinds: Set<FileKind>
    /// Patterns written the way `.gitignore` writes them: `*.snap`, `docs/`, `src/**/fixtures`.
    public var hiddenPatterns: [String]
    /// The only part that isn't about every repository.
    public var hiddenPaths = HiddenPaths()

    public init(hiddenKinds: Set<FileKind> = [], hiddenPatterns: [String] = []) {
        self.hiddenKinds = hiddenKinds
        self.hiddenPatterns = hiddenPatterns
    }

    /// Filters saved before there were hidden paths don't have any.
    public init(from decoder: any Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        hiddenKinds = try saved.decode(Set<FileKind>.self, forKey: .hiddenKinds)
        hiddenPatterns = try saved.decode([String].self, forKey: .hiddenPatterns)
        hiddenPaths = try saved.decodeIfPresent(HiddenPaths.self, forKey: .hiddenPaths) ?? HiddenPaths()
    }
}

extension FileFilter {
    /// The files that are left, in the same order. Files in `kept` always are: they have
    /// comments, and a comment nobody can find is as good as lost. Those in `done` were read.
    public func files(in pullRequest: PullRequest, keeping kept: Set<String> = [], leavingOut done: Set<String> = []) -> [ChangedFile] {
        let repository = pullRequest.link.repositoryName
        let patterns = patterns

        return pullRequest.files.filter { file in
            let isHidden = done.contains(file.path) || hides(file, by: patterns) || hiddenPaths.reason(for: file.path, in: repository) != nil
            return kept.contains(file.path) || !isHidden
        }
    }

    /// Adds a pattern once. Anything already hidden by it stays so.
    public mutating func hide(_ pattern: String) {
        if !hiddenPatterns.contains(pattern) { hiddenPatterns.append(pattern) }
    }

    /// Patterns that say nothing are skipped, so that a bad one never hides a file.
    private var patterns: [GlobPattern] { hiddenPatterns.compactMap { try? GlobPattern($0) } }

    private func hides(_ file: ChangedFile, by patterns: [GlobPattern]) -> Bool {
        if !patterns.isEmpty {
            let path = file.path.split(separator: "/")
            if patterns.contains(where: { $0.matches(path) }) { return true }
        }
        return !hiddenKinds.isEmpty && file.kind.map(hiddenKinds.contains) == true
    }
}

extension ChangedFile {
    /// The pattern for this file and those like it: `*.test.ts`, `*.snap`, or its own name when
    /// the ending says too little, as with `package-lock.json`.
    public var patternForSimilarFiles: String {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count > 1, !parts[0].isEmpty else { return name }

        // `*.test.ts` and `*.config.js`, but not `*.1.js` out of a version number.
        if parts.count > 2, let kind = parts.dropLast().last, !kind.isEmpty, kind.allSatisfy(\.isLetter) {
            return "*.\(kind).\(parts[parts.count - 1])"
        }
        return kind == .generated && ["json", "yaml", "yml"].contains(fileExtension) ? name : "*.\(parts[parts.count - 1])"
    }
}
