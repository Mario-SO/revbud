import Fixtures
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

        #expect(review.number(forNew: wider) == 2)
        review.comment(on: wider, saying: "second")
        #expect(review.comments.map(\.text) == ["first", "second"])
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
