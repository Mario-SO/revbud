import Accounts
import PullRequests
import Reviews
import SwiftUI

/// Words that must be the same in every app.

extension PullRequestProblem {
    public var explanation: String {
        switch self {
        case .notFound:
            "GitHub can’t find this pull request. Check the link, and that revbud can read its repository."
        case .forbidden:
            "GitHub doesn’t let revbud read this repository. Its organization may have to approve revbud or your token first."
        case .rateLimited(let date?):
            "GitHub is limiting requests from this network. Try again after \(date.formatted(date: .omitted, time: .shortened))."
        case .rateLimited(nil):
            "GitHub is limiting requests from this network. Try again in a few minutes."
        case .offline:
            "You’re offline. Connect to the internet and try again."
        case .signInExpired:
            "Your GitHub sign-in ran out. Connect GitHub again."
        case .changedWhileReading:
            "New commits arrived while the pull request was loading. Open it again."
        case .unexpected(let detail):
            detail
        }
    }
}

extension SignInProblem {
    public var explanation: String {
        switch self {
        case .refused: "GitHub wasn’t connected because the request was cancelled."
        case .codeExpired: "The code ran out. Connect again to get a new one."
        case .tokenRefused: "GitHub doesn’t accept this token. Check that you copied all of it and that it hasn’t expired."
        case .offline: "You’re offline. Connect to the internet and try again."
        case .unexpected(let detail): detail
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

extension Comment {
    /// How it starts, in one paragraph, for where there is no room for all of it.
    public var excerpt: String {
        let longest = 240
        // A little more than is shown, because the empty lines go.
        let start = text.prefix(longest * 2)
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        let isAll = start.count <= longest && text.count <= longest * 2
        return isAll ? start : start.prefix(longest).trimmingCharacters(in: .whitespaces) + "…"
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
    /// Why there is nothing to read, when no file shows.
    public var explanationWithoutFiles: String {
        files.isEmpty ? "No files changed" : "Every file is hidden"
    }

    /// Shown whenever the file list is shorter than it should be.
    public var warningAboutMissingFiles: String? {
        guard missingFileCount > 0 else { return nil }
        return "GitHub sent \(files.count.formatted()) of \(changedFileCount.formatted()) files. This review is not complete."
    }
}
