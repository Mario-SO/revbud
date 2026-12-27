import Fixtures
import PullRequests
import Reviews
import Testing

@MainActor
struct MarkupTests {
    private let markup = Markup()
    private let review = Review(of: .fixture())

    @Test func stretchesASelectionWithinAFile() {
        markup.mark(.new(11), in: "src/worker.rs", extending: false)
        markup.mark(.new(13), in: "src/worker.rs", extending: true)
        #expect(markup.selection == Selection(path: "src/worker.rs", anchor: .new(11), head: .new(13)))

        markup.mark(.new(1), in: "src/retry.rs", extending: true)
        #expect(markup.selection == Selection(path: "src/retry.rs", anchor: .new(1)))
    }

    @Test func turnsASelectionIntoADraft() {
        markup.mark(.new(2), in: "src/retry.rs", extending: false)
        markup.beginComment(in: review)

        #expect(markup.draft?.passage == review.passage("src/retry.rs", .new(2)))
        #expect(markup.selection == nil)
        #expect(markup.passage(in: review.pullRequest.files[1]) == markup.draft?.passage)
        #expect(markup.passage(in: review.pullRequest.files[0]) == nil)
    }

    @Test func aDraftHasToSaySomething() {
        markup.mark(.new(2), in: "src/retry.rs", extending: false)
        markup.beginComment(in: review)
        markup.draft?.text = " \n"
        #expect(markup.draft?.isWritten == false)

        markup.draft?.text = "Cap it."
        #expect(markup.draft?.isWritten == true)
    }

    @Test func onlyNewWordsCanBeLost() {
        var review = review
        review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "Cap it.")

        markup.beginRewriting(review.comments[0], in: review)
        #expect(markup.draft?.hasNewWords == false)
        markup.draft?.text = "Cap the exponent."
        #expect(markup.draft?.hasNewWords == true)
        markup.draft?.text = ""
        #expect(markup.draft?.hasNewWords == false)
    }

    @Test func aDraftIsNumberedByWhereItSits() {
        var review = review
        review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "Cap the exponent.")

        markup.mark(.new(12), in: "src/worker.rs", extending: false)
        markup.beginComment(in: review)
        #expect(markup.draft?.number == 1)
        #expect(markup.number(of: review.comments[0], in: review) == 2)

        markup.mark(.new(3), in: "src/retry.rs", extending: false)
        markup.beginComment(in: review)
        #expect(markup.draft?.number == 2)
        #expect(markup.number(of: review.comments[0], in: review) == 1)
    }
}
