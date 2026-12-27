import PullRequests
import Reviews
import SwiftUI

/// Words that must be the same in every app.

extension PullRequestProblem {
    public var explanation: String {
        switch self {
        case .notFound:
            "GitHub can’t find this pull request. Check the link. If the repository is private, revbud can’t open it yet."
        case .rateLimited(let date?):
            "GitHub is limiting requests from this network. Try again after \(date.formatted(date: .omitted, time: .shortened))."
        case .rateLimited(nil):
            "GitHub is limiting requests from this network. Try again in a few minutes."
        case .offline:
            "You’re offline. Connect to the internet and try again."
        case .changedWhileReading:
            "New commits arrived while the pull request was loading. Open it again."
        case .unexpected(let detail):
            detail
        }
    }
}

extension SecondPass {
    public var announcement: String {
        "New commits, now at \(pullRequest.head.revision). Each comment shows what happened to its code."
    }
}

extension SecondPass.Outcome {
    public var label: String {
        switch self {
        case .changed: "Code changed"
        case .untouched: "Not changed"
        case .unclear: "Check by hand"
        }
    }
}

extension Passage {
    /// "Lines 55–61", or "Removed line 12" when the code is only on the old side.
    public var lineLabel: String {
        guard let numbers = newNumbers ?? removedNumbers else { return "" }

        let lines = numbers.count == 1
            ? "line \(numbers.lowerBound)"
            : "lines \(numbers.lowerBound)–\(numbers.upperBound)"
        return newNumbers == nil ? "Removed \(lines)" : lines.prefix(1).uppercased() + lines.dropFirst()
    }
}

extension ChangedFile {
    public var explanationWithoutLines: String {
        change == .renamed && additions + deletions == 0
            ? "Renamed from \(previousPath ?? "another file"), with no other changes."
            : "GitHub didn’t send the lines of this file. It may be binary or too large."
    }
}

extension PullRequest {
    /// Shown whenever the file list is shorter than it should be.
    public var warningAboutMissingFiles: String? {
        guard missingFileCount > 0 else { return nil }
        return "GitHub sent \(files.count) of \(changedFileCount) files. This review is not complete."
    }
}
