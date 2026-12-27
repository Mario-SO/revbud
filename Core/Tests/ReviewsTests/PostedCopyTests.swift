import Fixtures
import Foundation
import PullRequests
import Reviews
import Testing

/// Each comment shows once: GitHub's copy where that is, and revbud's own everywhere else.
struct PostedCopyTests {
    private var review = Review(of: .fixture())
    private let first: UUID, second: UUID

    init() {
        first = review.comment(on: review.passage("src/worker.rs", .new(11), .new(12)), saying: "First")!
        second = review.comment(on: review.passage("src/worker.rs", .new(12)), saying: "Second")!
    }

    @Test mutating func knowsACommentByItsReviewWhateverItSaysNow() {
        review.markAsPosted(review.comments, with: 7)
        let conversation = talk([note(1, "Changed on GitHub", review: 7), note(2, " First\r\n", review: 7)])
        review.recognize(in: conversation)

        #expect(review.comments(shownIn: conversation) == [first, second])
        #expect(review.comment(startingWith: conversation.discussions[0])?.id == second)
        #expect(review.comment(startingWith: conversation.discussions[1])?.id == first)
    }

    @Test mutating func remembersThemOnceTheyWereSeen() throws {
        review.markAsPosted(review.comments, with: 7)
        review.recognize(in: talk([note(1, "First", review: 7), note(2, "Second", review: 7)]))
        let saved = try JSONDecoder().decode(Review.self, from: JSONEncoder().encode(review))

        let edited = talk([note(1, "Something else"), note(2, "Another", isResolved: true)])
        #expect(saved == review)
        #expect(saved.comments(shownIn: edited) == [first, second])
    }

    /// Reviews from before only know that a comment was posted.
    @Test mutating func knowsOlderCommentsByPlaceWordsAndAuthor() {
        review.markAsPosted(review.comments)
        let notByMe = talk([note(1, "First", author: "bo")]), elsewhere = talk([note(1, "First", at: .new(13))])
        let otherWords = talk([note(1, "Firstly")]), nobody = talk([note(1, "First")], reader: nil)
        for conversation in [notByMe, elsewhere, otherWords, nobody] {
            var review = review
            review.recognize(in: conversation)
            #expect(review.comments(shownIn: conversation).isEmpty)
        }

        let conversation = talk([note(1, "First\n", author: "Ann")])
        review.recognize(in: conversation)
        #expect(review.comments(shownIn: conversation) == [first])
    }

    @Test mutating func neverTakesACommentThatWasNotPosted() {
        review.recognize(in: talk([note(1, "First"), note(2, "Second")]))
        #expect(review.comments(shownIn: talk([note(1, "First"), note(2, "Second")])).isEmpty)
    }

    /// Wherever the diff doesn't show GitHub's copy, revbud's own has to stay.
    @Test mutating func keepsItsOwnWhereGitHubsIsNotShown() {
        review.markAsPosted(review.comments, with: 7)
        review.recognize(in: talk([note(1, "First", review: 7), note(2, "Second", review: 7)]))

        #expect(review.comments(shownIn: talk([])).isEmpty)
        #expect(review.comments(shownIn: talk([note(1, "First", isOutdated: true)])).isEmpty)
        #expect(review.comments(shownIn: talk([note(1, "First", at: .new(13))])).isEmpty)
        #expect(review.comments(shownIn: talk([note(1, "First")]), underLines: false).isEmpty)
        #expect(review.comments(shownIn: talk([note(1, "First")])) == [first])
    }

    /// The code changed before GitHub's copy was read, so it has no line any more.
    @Test mutating func knowsAnOutdatedCopyByItsFirstLine() {
        review.markAsPosted(review.comments, with: 7)
        let outdated = note(1, "Changed on GitHub", at: nil, first: .new(12), isOutdated: true, review: 7)
        review.recognize(in: talk([outdated]))
        #expect(review.comment(startingWith: outdated)?.id == first)
        #expect(review.comments(shownIn: talk([outdated])).isEmpty)
    }

    /// GitHub takes these in the review's text. That shows beside the diff, not in it.
    @Test mutating func keepsACommentOnAFileInTheDiff() {
        let file = review.comment(on: .file("src/retry.rs"), saying: "Split this")!
        let whole = review.comment(on: .pullRequest, saying: "Describe it")!
        review.markAsPosted(review.comments.filter { [file, whole].contains($0.id) }, with: 7)
        let text = Message(id: "review 7", author: "ann", text: "Describe it\n\nSplit this", date: .distantPast, verdict: .comment, review: 7)
        let conversation = Conversation(messages: [text], reader: "ann")
        review.recognize(in: conversation)

        #expect(review.comments(shownIn: conversation) == [whole])
        #expect(review.comments(shownIn: conversation, underLines: false) == [whole])
    }

    @Test mutating func findsTheCommentUnderALineAmongThoseThatShow() {
        #expect(review.comment(on: .new(12), in: "src/worker.rs")?.id == first)
        #expect(review.comment(on: .new(12), in: "src/worker.rs", leavingOut: [first])?.id == second)
        #expect(review.comment(on: .new(12), in: "src/worker.rs", leavingOut: [first, second]) == nil)
    }

    /// Saved before revbud knew which comment is which on GitHub.
    @Test mutating func opensOlderReviews() throws {
        review.markAsPosted(review.comments, with: 7)
        var saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(review)) as? [String: Any])
        saved["postedWith"] = nil
        saved["copies"] = nil
        let older = try JSONDecoder().decode(Review.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(older.comments == review.comments)
        #expect(older.unpostedComments.isEmpty)
    }

    private func talk(_ discussions: [Discussion], reader: String? = "ann") -> Conversation {
        Conversation(discussions: discussions, reader: reader)
    }

    private func note(
        _ id: Int, _ text: String, author: String = "ann", at position: LinePosition? = .new(12), first: LinePosition? = nil,
        isOutdated: Bool = false, isResolved: Bool = false, review: Int? = nil
    ) -> Discussion {
        Discussion(
            path: "src/worker.rs", position: position, firstPosition: first, isOutdated: isOutdated, isResolved: isResolved,
            messages: [Message(id: "comment \(id)", author: author, text: text, date: .distantPast, review: review)]
        )!
    }
}
