import Fixtures
import PullRequests
import Reviews
import Testing

struct ReviewToPostTests {
    @Test func putsWhatGitHubTakesUnderItsLines() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .old(11), .new(12)), saying: "Early return")
        review.comment(on: .file("src/retry.rs"), saying: "Split this")
        review.comment(on: .pullRequest, saying: "Describe it")
        let post = ReviewToPost(review, verdict: .requestChanges, words: " Nearly. ")

        #expect(post.notes.map(\.path) == ["src/worker.rs"])
        #expect(post.notes.map(\.start) == [.old(11)])
        #expect(post.notes.map(\.end) == [.new(12)])
        #expect(post.text == "Nearly.\n\nDescribe it\n\n**`src/retry.rs`**\n\nSplit this")
        #expect(post.comments == review.comments)
        #expect(post.revision == review.pullRequest.head.revision)
    }

    /// GitHub would refuse the whole review for one such line.
    @Test func quotesLinesThatAreNotInTheDiff() throws {
        var review = Review(of: .fixture())
        let file = review.pullRequest.files[0].showing([.unchanged("use std;", old: 1, new: 1)])
        review.comment(on: try #require(Passage(in: file, from: .new(1), to: .new(1))), saying: "Needed?")
        let post = ReviewToPost(review, verdict: .comment, words: "")

        #expect(post.notes.isEmpty)
        #expect(post.text == "**`src/worker.rs:1`**\n\n```\nuse std;\n```\n\nNeeded?")
    }

    @Test func leavesOutWhatIsThereAlready() {
        var review = Review(of: .fixture())
        review.comment(on: .pullRequest, saying: "First")
        review.markAsPosted(review.comments)
        review.comment(on: .pullRequest, saying: "Second")

        #expect(ReviewToPost(review, verdict: .comment, words: "").text == "Second")
    }

    @Test func onlyAnApprovalNeedsNoWords() {
        let review = Review(of: .fixture())
        #expect(ReviewToPost(review, verdict: .approve, words: "").saysSomething)
        #expect(!ReviewToPost(review, verdict: .comment, words: " ").saysSomething)
        #expect(!ReviewToPost(review, verdict: .requestChanges, words: "").saysSomething)
    }
}
