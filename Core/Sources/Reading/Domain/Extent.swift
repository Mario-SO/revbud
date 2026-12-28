import PullRequests

/// How much of each file is shown: the changes alone or the whole file, with whitespace or without,
/// and the lines someone asked for in between.
struct Extent {
    /// How many lines come with one press.
    static let step = 20

    var ignoresWhitespace = false
    var showsWholeFiles = false
    /// The files that are the other way round.
    private(set) var exceptions: Set<String> = []
    /// Lines that comments are about. They show whatever else doesn't.
    private var quoted: [String: [DiffLine]] = [:]
    /// Whole files, where somebody has read them. Nil for one that can't be shown whole.
    private var texts: [String: String?] = [:]
    /// The new numbers of the lines asked for one by one.
    private var asked: [String: Set<Int>] = [:]

    func isWhole(_ path: String) -> Bool { showsWholeFiles != exceptions.contains(path) }

    /// Whether the rest of the file has to be read first. Without it only its changes can show.
    func needsText(of path: String) -> Bool { texts[path] == nil }

    /// Whether the rest of the file was looked for and isn't there.
    func isBeyondReach(_ path: String) -> Bool { texts[path] == .some(nil) }

    mutating func take(_ text: String?, of file: ChangedFile) {
        texts[file.path] = .some(text.flatMap { file.linesLeftOut(of: $0) == nil ? nil : $0 })
    }

    mutating func setWhole(_ path: String, _ isWhole: Bool) {
        if isWhole == showsWholeFiles { exceptions.remove(path) } else { exceptions.insert(path) }
        if !isWhole { asked[path] = nil }
    }

    mutating func ask(for lines: some Sequence<Int>, of path: String) { asked[path, default: []].formUnion(lines) }

    /// Returns `false` when they were the same.
    mutating func quote(_ lines: [String: [DiffLine]]) -> Bool {
        guard lines != quoted else { return false }
        quoted = lines
        return true
    }

    /// The commits changed, and so did the lines.
    mutating func forgetTexts() {
        texts = [:]
        asked = [:]
    }

    /// What decides how a file looks.
    func parts(of file: ChangedFile) -> Parts {
        Parts(
            file: file, text: texts[file.path] ?? nil, ignoresWhitespace: ignoresWhitespace, isWhole: isWhole(file.path),
            quoted: quoted[file.path] ?? [], asked: asked[file.path] ?? []
        )
    }

    struct Parts: Equatable {
        /// As GitHub sent it.
        let file: ChangedFile
        let text: String?
        let ignoresWhitespace: Bool
        let isWhole: Bool
        let quoted: [DiffLine]
        let asked: Set<Int>
    }
}

/// Every file as it was shown last, with whitespace and without. Most stay the same when one
/// changes, and then the very same lines are used again: nothing has to compare or draw them.
struct ShownFiles {
    private var files: [Look: (parts: Extent.Parts, file: ChangedFile)] = [:]

    private struct Look: Hashable {
        let path: String
        let ignoresWhitespace: Bool
    }

    mutating func callAsFunction(_ parts: Extent.Parts) -> ChangedFile {
        let look = Look(path: parts.file.path, ignoresWhitespace: parts.ignoresWhitespace)
        if let known = files[look], known.parts == parts { return known.file }

        let file = parts.shown
        files[look] = (parts, file)
        return file
    }
}

private extension Extent.Parts {
    var shown: ChangedFile {
        let file = ignoresWhitespace ? file.ignoringWhitespace(keeping: Set(quoted.map(\.id))) : file

        guard let text, let leftOut = file.linesLeftOut(of: text) else { return file.showing(quoted) }
        if isWhole { return file.showingEverything(leftOut) }

        let known = file.hunks.reduce(0) { $0 + $1.lines.count { $0.newNumber != nil } }
        return file.showing(
            leftOut.filter { asked.contains($0.newNumber ?? 0) } + quoted,
            lineCount: known + leftOut.count
        )
    }
}
