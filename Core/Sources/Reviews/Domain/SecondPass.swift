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
        case untouched(Passage)
        /// The new diff does not show enough to tell.
        case unclear
    }

    public let pullRequest: PullRequest
    public let outcomes: [Comment.ID: Outcome]

    /// Returns `nil` when nothing was pushed since the review.
    public init?(over review: Review, at latest: PullRequest) {
        guard latest.head.revision != review.pullRequest.head.revision else { return nil }

        pullRequest = latest
        outcomes = Dictionary(uniqueKeysWithValues: review.comments.map {
            ($0.id, Self.outcome(of: $0.passage, in: latest))
        })
    }

    public func comments(in review: Review, where matches: (Outcome) -> Bool) -> [Comment] {
        review.comments.filter { outcomes[$0.id].map(matches) ?? false }
    }

    private static func outcome(of passage: Passage, in latest: PullRequest) -> Outcome {
        guard let file = latest.file(knownAs: passage.path) else {
            return latest.missingFileCount > 0 ? .unclear : passage.outcomeWhenAbsent
        }
        guard case .hunks = file.content else { return .unclear }

        return passage.relocated(in: file).map(Outcome.untouched) ?? passage.outcomeWhenAbsent
    }
}

private extension Passage {
    /// An edited line always shows in a diff, so if it is absent it changed. A passage with
    /// unchanged lines may only have scrolled out of the diff's context.
    var outcomeWhenAbsent: SecondPass.Outcome {
        lines.contains { $0.kind == .unchanged } ? .unclear : .changed
    }
}
