import Fixtures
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
        first.comment(on: first.review!.passage("src/retry.rs", .new(2)), saying: "No jitter")
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.failure(.offline)), library: library)
        await second.resume()

        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func reopeningASavedReviewLooksForNewCommits() async {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        await first.open(link)
        first.comment(on: first.review!.passage("src/retry.rs", .new(2)), saying: "No jitter")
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
        second.comment(on: second.review!.passage("src/retry.rs", .new(2)), saying: "No jitter")
        second.moveOn()

        #expect(second.review?.pullRequest.head.revision == Revision("c41e9b2"))
        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func putsBackRemovedComments() async {
        let desk = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: LibraryInMemory())
        await desk.open(link)
        desk.comment(on: desk.review!.passage("src/worker.rs", .new(11)), saying: "One")
        desk.comment(on: desk.review!.passage("src/retry.rs", .new(2)), saying: "Two")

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
        desk.comment(on: desk.review!.passage("src/retry.rs", .new(2)), saying: "No jitter")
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
        first.comment(on: first.review!.passage("src/retry.rs", .new(2)), saying: "No jitter")
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(.success(.fixture())), library: library)
        async let resuming: Void = second.resume()
        async let opening: Void = second.open(link)
        _ = await (resuming, opening)

        #expect(second.review?.comments.count == 1)
    }
}

private struct SourceInMemory: PullRequestSource {
    let answer: Result<PullRequest, PullRequestProblem>

    init(_ answer: Result<PullRequest, PullRequestProblem>) {
        self.answer = answer
    }

    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest {
        try answer.get()
    }
}

private actor LibraryInMemory: ReviewLibrary {
    private var saved: [Review.ID: Review] = [:]

    func reviews() -> [Review] { saved.values.sorted { $0.openedAt > $1.openedAt } }
    func save(_ review: Review) { saved[review.id] = review }
    func remove(_ id: Review.ID) { saved[id] = nil }
}
