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

extension Comment.Subject {
    /// "Lines 55–61", "Whole file" or "Whole pull request".
    public var label: String {
        switch self {
        case .lines(let passage): passage.lineLabel
        case .file: "Whole file"
        case .pullRequest: "Whole pull request"
        }
    }
}

extension PullRequest.State {
    public var label: String { rawValue.capitalized }
}

extension Verdict {
    /// What someone does with it.
    public var action: String {
        switch self {
        case .comment: "Comment"
        case .approve: "Approve"
        case .requestChanges: "Request changes"
        }
    }

    /// What someone did with it, after their name. A comment needs no such words.
    public var deed: String? {
        switch self {
        case .comment: nil
        case .approve: "approved"
        case .requestChanges: "requested changes"
        }
    }
}

extension Check.State {
    public var symbol: String {
        switch self {
        case .failed: "xmark.circle.fill"
        case .needsAction: "exclamationmark.circle.fill"
        case .running: "circle.dotted"
        case .passed: "checkmark.circle.fill"
        case .skipped: "minus.circle"
        }
    }

    public var label: String {
        switch self {
        case .failed: "Failed"
        case .needsAction: "Waiting for someone"
        case .running: "Running"
        case .passed: "Passed"
        case .skipped: "Skipped"
        }
    }
}

extension [Check] {
    /// "2 failed, 14 passed", with what matters most first.
    public var announcement: String {
        let parts = Check.State.allCases.compactMap { state in
            let total = count(state)
            return total > 0 ? "\(total) \(state.label.lowercased())" : nil
        }
        return parts.isEmpty ? "No checks" : parts.prefix(2).joined(separator: ", ")
    }
}

extension PostingProblem {
    public var explanation: String {
        switch self {
        case .notSignedIn: "Connect GitHub to post a review."
        case .mayNotWrite: "GitHub doesn’t let revbud post here. It takes a token that may write to this repository’s pull requests."
        case .offline: "You’re offline, so nothing was posted. Connect to the internet and try again."
        case .refused(let reason): "GitHub didn’t take the review: \(reason)"
        case .unanswered: "GitHub didn’t answer, and may have posted the review all the same. Look at the pull request before you try again."
        }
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
        if content == .hunks([]) { return "Only whitespace changed." }
        return change == .renamed && additions + deletions == 0
            ? "Renamed from \(previousPath ?? "another file"), with no other changes."
            : "GitHub didn’t send the lines of this file. It may be binary or too large."
    }
}

extension Gap {
    /// The function the next lines are in, or how many lines are left out.
    public var label: String {
        context ?? count.map { $0 == 1 ? "1 unchanged line" : "\($0.formatted()) unchanged lines" } ?? "Rest of the file"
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
