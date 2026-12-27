import PullRequests

/// How a passage is written out in plain text, for a prompt or for GitHub.
extension Passage {
    /// `src/worker.rs:43-49`, `src/worker.rs, removed line 12`, or both joined with "and".
    public var location: String {
        let removed = removedNumbers.map { "removed line\($0.count == 1 ? "" : "s") \($0.dashed)" }

        return switch (newNumbers, removed) {
        case (let new?, let removed?): "\(path):\(new.dashed) and \(removed)"
        case (let new?, nil): "\(path):\(new.dashed)"
        case (nil, let removed?): "\(path), \(removed)"
        case (nil, nil): path
        }
    }

    /// The code in a fence. With removed lines in it, it reads as a diff.
    public var quotation: String {
        let isDiff = removedNumbers != nil
        let code = lines
            .map { isDiff ? $0.kind.marker + $0.text : $0.text }
            .joined(separator: "\n")
        let fence = String(repeating: "`", count: max(3, code.longestRun(of: "`") + 1))

        return "\(fence)\(isDiff ? "diff" : "")\n\(code)\n\(fence)"
    }
}

private extension DiffLine.Kind {
    var marker: String {
        switch self {
        case .unchanged: " "
        case .added: "+"
        case .removed: "-"
        }
    }
}

private extension ClosedRange<Int> {
    var dashed: String { count == 1 ? "\(lowerBound)" : "\(lowerBound)-\(upperBound)" }
}

private extension String {
    func longestRun(of character: Character) -> Int {
        reduce(into: (current: 0, longest: 0)) { run, next in
            run.current = next == character ? run.current + 1 : 0
            run.longest = max(run.longest, run.current)
        }.longest
    }
}
