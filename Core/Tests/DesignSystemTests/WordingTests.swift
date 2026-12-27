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

    @Test(arguments: [
        ("Cap it.", "Cap it."),
        ("Cap it.\n\n  And add a test.\n", "Cap it. And add a test."),
        (String(repeating: "ab", count: 120), String(repeating: "ab", count: 120)),
        (String(repeating: "ab", count: 1500), String(repeating: "ab", count: 120) + "…"),
        ("Cap it." + String(repeating: "\n", count: 600) + "And add a test.", "Cap it.…"),
    ])
    func saysHowALongCommentStarts(text: String, excerpt: String) throws {
        var review = review
        review.comment(on: review.passage("src/worker.rs", .new(11)), saying: text)
        #expect(review.comments[0].excerpt == excerpt)
    }
}
