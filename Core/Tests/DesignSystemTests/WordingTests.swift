import DesignSystem
import Fixtures
import PullRequests
import Reviews
import Testing

struct WordingTests {
    private let review = Review(of: .fixture())

    @Test func namesTheLinesOfAPassage() {
        #expect(review.passage("src/worker.rs", .new(11), .new(13)).lineLabel == "Lines 11–13")
        #expect(review.passage("src/worker.rs", .new(11)).lineLabel == "Line 11")
        #expect(review.passage("src/worker.rs", .old(11)).lineLabel == "Removed line 11")
    }
}
