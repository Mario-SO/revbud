import PullRequests

/// What became of each comment after the author pushed again.
///
/// It reports what happened to the code and stops there. "Changed" is a reason to look, not a
/// claim that the problem was fixed: only the reviewer can say that.
public struct SecondPass: Hashable, Sendable {
    public enum Outcome: Hashable, Sendable {
        /// The commented code is gone or reads differently now.
        case changed
        /// The commented code is still there word for word, possibly on other lines.
        case untouched(Comment.Subject)
        /// The new diff does not show enough to tell.
        case unclear
    }

    public let pullRequest: PullRequest
    public let outcomes: [Comment.ID: Outcome]

    /// Returns `nil` when nothing was pushed since the review.
    ///
    /// - Parameter whole: The same version with every line of some files, to tell more by.
    public init?(over review: Review, at latest: PullRequest, reading whole: PullRequest? = nil) {
        guard latest.head.revision != review.pullRequest.head.revision else { return nil }

        pullRequest = latest
        outcomes = Dictionary(uniqueKeysWithValues: review.comments.map {
            ($0.id, Self.outcome(of: $0.subject, in: latest, whole: whole, before: review.pullRequest))
        })
    }

    /// The files whose diffs don't show enough to tell. Seeing all of their lines settles it.
    public func pathsToRead(for review: Review) -> Set<String> {
        Set(comments(in: review) { $0 == .unclear }.compactMap { comment in
            guard let passage = comment.passage, let file = pullRequest.file(knownAs: passage.path), file.canShowWholeFile else { return nil }
            return file.path
        })
    }

    /// What a comment is about now, or `nil` when that is gone.
    func subject(of comment: Comment) -> Comment.Subject? {
        if case .untouched(let subject) = outcomes[comment.id] { return subject }

        return switch comment.subject {
        case .pullRequest: .pullRequest
        case .file(let path): pullRequest.file(knownAs: path).map { .file($0.path) }
        case .lines: nil
        }
    }

    public func comments(in review: Review, where matches: (Outcome) -> Bool) -> [Comment] {
        review.comments.filter { outcomes[$0.id].map(matches) ?? false }
    }

    private static func outcome(of subject: Comment.Subject, in latest: PullRequest, whole: PullRequest?, before: PullRequest) -> Outcome {
        switch subject {
        case .pullRequest: return .unclear
        case .lines(let passage): return outcome(of: passage, in: whole ?? latest)
        case .file(let path):
            guard let file = latest.file(knownAs: path) else { return latest.missingFileCount > 0 ? .unclear : .changed }
            return file == before.file(at: path) ? .untouched(subject) : .changed
        }
    }

    private static func outcome(of passage: Passage, in latest: PullRequest) -> Outcome {
        guard let file = latest.file(knownAs: passage.path) else {
            return latest.missingFileCount > 0 ? .unclear : passage.outcomeWhenAbsent
        }
        guard case .hunks = file.content else { return .unclear }

        if let found = passage.relocated(in: file) { return .untouched(.lines(found)) }
        return file.isWhole ? .changed : passage.outcomeWhenAbsent
    }
}

private extension ChangedFile {
    /// Whether every line of it is there, so that what can't be found is gone.
    var isWhole: Bool { lineCount != nil && gaps.allSatisfy { $0 == nil } }
}

private extension Passage {
    /// An edited line always shows in a diff, so if it is absent it changed. A passage with
    /// unchanged lines may only have scrolled out of the diff's context.
    var outcomeWhenAbsent: SecondPass.Outcome {
        lines.contains { $0.kind == .unchanged } ? .unclear : .changed
    }
}
