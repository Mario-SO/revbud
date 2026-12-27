import Fixtures
import Foundation
import PullRequests
import Reviews
import Testing

struct ReviewTests {
    @Test func numbersCommentsInReadingOrder() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "third")
        review.comment(on: review.passage("src/worker.rs", .new(13)), saying: "second")
        review.comment(on: review.passage("src/worker.rs", .new(11)), saying: "first")

        #expect(review.comments.map(\.text) == ["first", "second", "third"])
        #expect(review.comments.map(review.number(of:)) == [1, 2, 3])
    }

    @Test func keepsCommentsOnTheSameLineInTheOrderTheyWereWritten() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .new(13)), saying: "first")
        let wider = review.passage("src/worker.rs", .new(11), .new(13))

        #expect(review.number(forNew: .lines(wider)) == 2)
        review.comment(on: wider, saying: "second")
        #expect(review.comments.map(\.text) == ["first", "second"])
    }

    @Test func putsWhatIsAboutMoreFirst() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .new(10)), saying: "line")
        review.comment(on: .file("src/worker.rs"), saying: "file")
        review.comment(on: .pullRequest, saying: "all")

        #expect(review.comments.map(\.text) == ["all", "file", "line"])
        #expect(review.comments(in: review.pullRequest.files[0]).map(\.text) == ["file", "line"])
        #expect(review.commentsOnTheWhole.map(\.text) == ["all"])
    }

    @Test func ordersCommentsOnLinesTheDiffLeavesOut() throws {
        var review = Review(of: .fixture())
        let file = review.pullRequest.files[0].showing([.unchanged("a", old: 2, new: 2), .unchanged("b", old: 40, new: 42)])
        for number in [42, 13, 2] {
            review.comment(on: try #require(Passage(in: file, from: .new(number), to: .new(number))), saying: "\(number)")
        }
        #expect(review.comments.map(\.text) == ["2", "13", "42"])
    }

    @Test func opensCommentsSavedWhenAllWereAboutLines() throws {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .new(13)), saying: "line")
        review.comment(on: .file("src/worker.rs"), saying: "file")
        review.comment(on: .pullRequest, saying: "all")
        let data = try JSONEncoder().encode(review)
        #expect(try JSONDecoder().decode(Review.self, from: data) == review)

        // This is the form they had.
        let saved = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let line = try #require((saved["comments"] as? [[String: Any]])?.last)
        #expect(Set(line.keys) == ["id", "passage", "text"])
    }

    @Test func ignoresAnEmptyComment() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/retry.rs", .new(1)), saying: "  \n")

        #expect(review.comments.isEmpty)
    }

    @Test func clearingTheTextRemovesTheComment() {
        var review = Review(of: .fixture())
        let id = review.comment(on: review.passage("src/retry.rs", .new(1)), saying: "Hm")!

        review.rewrite(id, as: "Better")
        #expect(review.comments.map(\.text) == ["Better"])

        review.rewrite(id, as: "")
        #expect(review.comments.isEmpty)
    }
}

struct ViewedFileTests {
    @Test func forgetsAFileTheAuthorChanged() throws {
        var review = Review(of: .fixture())
        review.mark(["src/worker.rs", "src/retry.rs"], asViewed: true)

        let retry = PullRequest.retryPatch.replacing("2u32", with: "3u32")
        review.moveOn(from: try #require(SecondPass(over: review, at: .fixture(revision: "new", retry: retry))))
        #expect(review.viewed == ["src/worker.rs"])
    }

    @Test func opensReviewsSavedBeforeThereWereViewedFiles() throws {
        var saved = try #require(JSONSerialization.jsonObject(
            with: JSONEncoder().encode(Review(of: .fixture()))
        ) as? [String: Any])
        saved["viewed"] = nil

        let review = try JSONDecoder().decode(Review.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(review.viewed.isEmpty)
        #expect(review.pullRequest == .fixture())
    }
}

struct CommentOnALineTests {
    @Test func prefersTheOneWrittenUnderTheLine() {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .new(11)), saying: "Under it.")
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(13)), saying: "Around it.")

        #expect(review.comment(on: .new(11), in: "src/worker.rs")?.text == "Under it.")
        #expect(review.comment(on: .new(12), in: "src/worker.rs")?.text == "Around it.")
        #expect(review.comment(on: .new(14), in: "src/worker.rs") == nil)
        #expect(review.comment(on: .new(1), in: "src/retry.rs") == nil)
    }
}

struct PassageTests {
    private let review = Review(of: .fixture())

    @Test func readsTheSameInBothDirections() {
        #expect(review.passage("src/worker.rs", .new(11), .new(13)) == review.passage("src/worker.rs", .new(13), .new(11)))
    }

    @Test func numbersNewAndRemovedLinesApart() {
        let passage = review.passage("src/worker.rs", .old(11), .new(12))

        #expect(passage.removedNumbers == 11...11)
        #expect(passage.newNumbers == 11...12)
    }

    @Test func stopsAtTheEdgeOfItsHunk() throws {
        let file = ChangedFile.fixture("a.txt", patch: "@@ -1 +1,2 @@\n a\n+b\n@@ -20 +21,2 @@\n+c\n d")

        let down = try #require(Passage(in: file, from: .new(1), to: .new(22)))
        let up = try #require(Passage(in: file, from: .new(22), to: .new(1)))

        #expect(down.newNumbers == 1...2)
        #expect(up.newNumbers == 21...22)
    }

    @Test func needsAStartThatExists() {
        #expect(Passage(in: review.pullRequest.files[0], from: .new(900), to: .new(901)) == nil)
    }
}
