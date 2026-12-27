import DesignSystem
import Fixtures
import PullRequests
import Reviews
import Testing

@MainActor
struct DiffRowTests {
    private let markup = Markup()
    private var review = Review(of: .fixture())

    @Test mutating func writesANewCommentUnderTheOthersOnItsLine() throws {
        commentTwice()
        markup.mark(.new(12), in: "src/worker.rs", extending: false)
        markup.beginComment(in: review)

        #expect(try notes() == ["First", "Second", "draft"])
    }

    @Test mutating func rewritesACommentInItsPlace() throws {
        commentTwice()
        markup.beginRewriting(try #require(review.comments.first), in: review)

        #expect(try notes() == ["draft", "Second"])
    }

    private mutating func commentTwice() {
        review.comment(on: review.passage("src/worker.rs", .new(11), .new(12)), saying: "First")
        review.comment(on: review.passage("src/worker.rs", .new(12), .new(12)), saying: "Second")
    }

    private func notes() throws -> [String] {
        let file = try #require(review.pullRequest.file(at: "src/worker.rs"))
        return file.rows(comments: review.comments(in: file), draft: markup.draft).compactMap { row in
            switch row {
            case .comment(let comment): comment.text
            case .draft: "draft"
            default: nil
            }
        }
    }
}
