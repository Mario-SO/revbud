import DesignSystem
import Fixtures
import PullRequests
import Reviews
import Testing

@MainActor
struct LineMarksTests {
    private let markup = Markup()
    private var review = Review(of: .fixture())

    @Test func bracketsTheSelectedLines() {
        markup.selection = Selection(path: "src/worker.rs", anchor: .new(11), head: .new(13))

        #expect(bracket() == "··┌│└··")
    }

    @Test mutating func leavesTheBracketOpenWhenTheNoteFollows() {
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(12)), saying: "Why here?")

        #expect(bracket(notesFollowLines: false) == "··┌└···")
        #expect(bracket(notesFollowLines: true) == "··┌│···")
    }

    @Test mutating func runsOneBracketThroughOverlappingComments() {
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(12)), saying: "Why here?")
        review.comment(on: review.passage("src/worker.rs", .new(12), .new(13)), saying: "Cap this.")

        #expect(bracket() == "··┌│└··")
    }

    @Test mutating func drawsTheCurrentMarkOverASavedOne() {
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(13)), saying: "Why here?")
        markup.selection = Selection(path: "src/worker.rs", anchor: .new(12))

        #expect(marks().compactMap(\.?.stage) == [.saved, .current, .saved])
    }

    @Test mutating func drawsNothingForAHiddenComment() throws {
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(13)), saying: "Why here?")
        let file = review.pullRequest.files[0]
        let hidden = Set(review.comments.map(\.id))
        let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: true, leavingOut: hidden)

        #expect(file.hunks.flatMap(\.lines).allSatisfy { marks[$0] == nil })
    }

    /// Lines are drawn again only when this says something changed.
    @Test func isTheSameUntilSomethingIsMarked() {
        let before = marks()
        let unmarked = LineMarks(in: review.pullRequest.files[0], of: review, markup: markup, notesFollowLines: true)
        #expect(unmarked == .none)
        #expect(marks() == before)

        markup.selection = Selection(path: "src/worker.rs", anchor: .new(12))
        #expect(LineMarks(in: review.pullRequest.files[0], of: review, markup: markup, notesFollowLines: true) != unmarked)
    }

    /// The bracket beside the first file, one character for each line.
    private func bracket(notesFollowLines: Bool = false) -> String {
        marks(notesFollowLines: notesFollowLines)
            .map { mark in
                guard let mark else { return "·" }
                return mark.opens ? "┌" : mark.closes ? "└" : "│"
            }
            .joined()
    }

    private func marks(notesFollowLines: Bool = false) -> [LineMark?] {
        let file = review.pullRequest.files[0]
        let marks = LineMarks(in: file, of: review, markup: markup, notesFollowLines: notesFollowLines)
        return file.hunks.flatMap(\.lines).map { marks[$0] }
    }
}
