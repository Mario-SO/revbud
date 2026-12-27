import Foundation
import PullRequests

/// A review the way GitHub takes it: a verdict, a text, and comments under lines.
///
/// GitHub only lets a review comment on lines its diff shows. Whatever is about something else
/// goes in the text, with the code it is about, so that nothing is left out without a word.
public struct ReviewToPost: Hashable, Sendable {
    public struct Note: Hashable, Sendable {
        public let path: String
        public let start: LinePosition
        public let end: LinePosition
        public let text: String
    }

    public let link: PullRequestLink
    /// What was read. GitHub ties the comments to it, whatever was pushed since.
    public let revision: Revision
    public let verdict: Verdict
    public let text: String
    public let notes: [Note]
    /// Every comment in it, wherever it went.
    public let comments: [Comment]

    /// - Parameter words: What the reviewer says about it all.
    public init(_ review: Review, verdict: Verdict, words: String) {
        let comments = review.unpostedComments
        let shown = Set(review.pullRequest.files.flatMap { file in
            file.hunks.lazy.flatMap(\.lines).map { Place(path: file.path, position: $0.id) }
        })
        var notes: [Note] = []
        var sections = [words.trimmingCharacters(in: .whitespacesAndNewlines)]

        for comment in comments {
            if let passage = comment.passage, passage.lines.allSatisfy({ shown.contains(Place(path: passage.path, position: $0.id)) }) {
                notes.append(Note(passage, text: comment.text))
            } else {
                sections.append(comment.section)
            }
        }

        link = review.id
        revision = review.pullRequest.head.revision
        self.verdict = verdict
        self.notes = notes
        self.comments = comments
        text = sections.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// GitHub takes an approval without a word, and nothing else.
    public var saysSomething: Bool {
        switch verdict {
        case .approve: true
        case .comment: !text.isEmpty || !notes.isEmpty
        // It wants to know what to change in the text, not only under lines.
        case .requestChanges: !text.isEmpty
        }
    }
}

extension Review {
    public var unpostedComments: [Comment] { comments.filter { !posted.contains($0.id) } }
}

private struct Place: Hashable {
    let path: String
    let position: LinePosition
}

private extension ReviewToPost.Note {
    init(_ passage: Passage, text: String) {
        self.init(path: passage.path, start: passage.lines[0].id, end: passage.lastPosition, text: text)
    }
}

private extension Comment {
    var section: String {
        switch subject {
        case .pullRequest: text
        case .file(let path): "**`\(path)`**\n\n\(text)"
        case .lines(let passage): "**`\(passage.location)`**\n\n\(passage.quotation)\n\n\(text)"
        }
    }
}
