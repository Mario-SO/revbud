import DesignSystem
import Fixtures
import Foundation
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

struct DiscussionRowTests {
    private let file = ChangedFile.fixture("a.txt", patch: "@@ -4,2 +5,2 @@\n-old\n+new\n same")

    @Test(arguments: [false, true])
    func showsWhatWasSaidUnderItsLine(isSplit: Bool) {
        let discussions = [talk("file", nil), talk("new", .new(5)), talk("left", .old(5)), talk("right", .new(6)), talk("old", .old(4))]
        let said = file.rows(discussions: discussions, isSplit: isSplit).compactMap { row in
            if case .discussion(let discussion) = row { discussion.id } else { nil }
        }
        #expect(said.first == "file")
        #expect(Set(said.dropFirst()) == ["old", "new", "left", "right"])
        #expect(said.count == 5)
        // Both are the same unchanged line, which GitHub names by either side.
        #expect(Set(said.suffix(2)) == ["left", "right"])
    }

    private func talk(_ id: String, _ position: LinePosition?) -> Discussion {
        Discussion(path: "a.txt", position: position, messages: [Message(id: id, author: "bo", text: id, date: .distantPast)])!
    }
}
