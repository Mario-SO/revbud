import Fixtures
import Foundation
import PullRequests
import Reviews
import Testing

@MainActor
struct ReviewDeskTests {
    private let link = PullRequest.fixture().link

    @Test func opensAPullRequestAndRemembersIt() async {
        let library = LibraryInMemory()
        let desk = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)

        await desk.open(link)
        await desk.finishSaving()

        #expect(desk.review?.id == link)
        #expect(desk.activity == .idle)
        #expect(await library.reviews().map(\.id) == [link])
    }

    @Test func explainsWhatWentWrong() async {
        let desk = ReviewDesk(source: SourceInMemory(.failure(.notFound)), library: LibraryInMemory())

        await desk.open(link)

        #expect(desk.review == nil)
        #expect(desk.problem?.link == link)
        #expect(desk.problem?.reason == .notFound)
    }

    @Test func carriesOnFromLastTime() async {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await first.open(link)
        first.comment(on: .lines(first.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.failure(.offline)), library: library)
        await second.resume()

        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func reopeningASavedReviewLooksForNewCommits() async {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await first.open(link)
        first.comment(on: .lines(first.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.success(.fixture(revision: "c41e9b2"))), library: library)
        await second.resume()
        await second.open(link)

        #expect(second.review?.pullRequest.head.revision.description == "7d1f0ac")
        #expect(second.secondPass?.pullRequest.head.revision == Revision("c41e9b2"))

        second.moveOn()

        #expect(second.review?.pullRequest.head.revision == Revision("c41e9b2"))
        #expect(second.secondPass == nil)
    }

    @Test func keepsACommentWrittenAfterLookingAgain() async {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await first.open(link)
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.success(.fixture(revision: "c41e9b2"))), library: library)
        await second.open(link)
        #expect(second.secondPass != nil)
        second.comment(on: .lines(second.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        second.moveOn()

        #expect(second.review?.pullRequest.head.revision == Revision("c41e9b2"))
        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func putsBackRemovedComments() async {
        let desk = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: LibraryInMemory())
        await desk.open(link)
        desk.comment(on: .lines(desk.review!.passage("src/worker.rs", .new(11))), saying: "One")
        desk.comment(on: .lines(desk.review!.passage("src/retry.rs", .new(2))), saying: "Two")

        for comment in desk.review!.comments { desk.remove(comment.id) }
        #expect(desk.review?.comments.isEmpty == true)
        desk.putBackComment()
        desk.putBackComment()
        desk.putBackComment()

        #expect(desk.review?.comments.map(\.text) == ["One", "Two"])
    }

    @Test func findsASavedReviewHoweverTheLinkIsTyped() async {
        let library = LibraryInMemory()
        let desk = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await desk.open(link)
        desk.comment(on: .lines(desk.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        desk.close()

        await desk.open(PullRequestLink(owner: "Acme", repository: "RELAY", number: link.number))

        #expect(desk.review?.comments.count == 1)
        #expect(desk.recentReviews.count == 1)
    }

    /// The library is still being read when the first link is opened, as when revbud starts.
    @Test func waitsForTheLibraryBeforeOpening() async {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await first.open(link)
        first.comment(on: .lines(first.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        async let resuming: Void = second.resume()
        async let opening: Void = second.open(link)
        _ = await (resuming, opening)

        #expect(second.review?.comments.count == 1)
    }
}

@MainActor
struct PostingFromTheDeskTests {
    private struct Poster: ReviewPoster {
        let answer: Result<URL, PostingProblem>
        func post(_: ReviewToPost) async throws(PostingProblem) -> URL { try answer.get() }
    }

    private func desk(answering answer: Result<URL, PostingProblem>) async -> ReviewDesk {
        let desk = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: LibraryInMemory(), poster: Poster(answer: answer))
        await desk.open(PullRequest.fixture().link)
        desk.comment(on: .file("src/retry.rs"), saying: "Split this")
        return desk
    }

    @Test func neverPostsTheSameCommentTwice() async throws {
        let desk = await desk(answering: .success(PullRequest.fixture().link.url))
        let review = try #require(desk.review)

        _ = try await desk.post(ReviewToPost(review, verdict: .comment, words: ""))
        #expect(desk.review?.unpostedComments.isEmpty == true)
        #expect(desk.review?.comments.count == 1)
    }

    @Test func keepsACommentThatWasRefused() async throws {
        let desk = await desk(answering: .failure(.mayNotWrite))
        let review = try #require(desk.review)

        await #expect(throws: PostingProblem.mayNotWrite) {
            _ = try await desk.post(ReviewToPost(review, verdict: .comment, words: ""))
        }
        #expect(desk.review?.unpostedComments.count == 1)
    }
}

@MainActor
struct LookingCloserTests {
    /// The comment is on a line that the new diff leaves out. Only the whole file can tell.
    @Test(arguments: [("ok", true), ("gone", false)])
    func findsACommentOutsideTheDiff(line: String, isThere: Bool) async {
        let old = PullRequest.fixture(worker: "@@ -1,3 +1,3 @@\n ok\n-a\n+b\n c")
        let new = PullRequest.fixture(revision: "new", worker: "@@ -9 +9 @@\n-x\n+y")
        let text = [line] + (2...8).map { "line \($0)" } + ["y"]
        let library = LibraryInMemory()
        var review = Review(of: old)
        let id = review.comment(on: review.passage("src/worker.rs", .new(1)), saying: "Hm")!
        await library.save(review)

        let desk = ReviewDesk(
            source: SourceInMemory(.success(new), texts: ["src/worker.rs": text.joined(separator: "\n") + "\n"]), library: library
        )
        await desk.open(old.link)

        if isThere {
            guard case .untouched = desk.secondPass?.outcomes[id] else { Issue.record("Not found"); return }
        } else {
            #expect(desk.secondPass?.outcomes[id] == .changed)
        }
        desk.moveOn()
        #expect(desk.review?.comments.count == (isThere ? 1 : 0))
        #expect(desk.review?.pullRequest == new)
    }
}

private struct SourceInMemory: PullRequestSource {
    let answer: Result<PullRequest, PullRequestProblem>
    var texts: [String: String] = [:]

    init(_ answer: Result<PullRequest, PullRequestProblem>, texts: [String: String] = [:]) {
        self.answer = answer
        self.texts = texts
    }

    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest {
        try answer.get()
    }

    func text(of path: String, in _: PullRequest) async throws(PullRequestProblem) -> String? { texts[path] }

    func conversation(on _: PullRequest) async throws(PullRequestProblem) -> Conversation {
        _ = try answer.get()
        return Conversation(messages: [Message(id: "1", author: "ines", text: "Ready", date: .distantPast)])
    }
}

private actor LibraryInMemory: ReviewLibrary {
    private var saved: [Review.ID: Review] = [:]

    func reviews() -> [Review] { saved.values.sorted { $0.openedAt > $1.openedAt } }
    func save(_ review: Review) { saved[review.id] = review }
    func remove(_ id: Review.ID) { saved[id] = nil }
}
