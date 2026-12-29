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
        let desk = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)

        await desk.open(link)
        await desk.finishSaving()

        #expect(desk.review?.id == link)
        #expect(desk.activity == .idle)
        #expect(await library.reviews().map(\.id) == [link])
    }

    @Test func explainsWhatWentWrong() async {
        let desk = ReviewDesk(source: SourceInMemory(answer: .failure(.notFound)), library: LibraryInMemory())

        await desk.open(link)

        #expect(desk.review == nil)
        #expect(desk.problem?.link == link)
        #expect(desk.problem?.reason == .notFound)
    }

    private func savedReview() async -> LibraryInMemory {
        let library = LibraryInMemory()
        let first = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        await first.open(link)
        first.comment(on: .lines(first.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        await first.finishSaving()
        return library
    }

    @Test func carriesOnFromLastTime() async {
        let library = await savedReview()
        let second = ReviewDesk(source: SourceInMemory(answer: .failure(.offline)), library: library)
        await second.resume()

        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func reopeningASavedReviewLooksForNewCommits() async {
        let library = await savedReview()
        let second = ReviewDesk(source: SourceInMemory(answer: .success(.fixture(revision: "c41e9b2"))), library: library)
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
        let first = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        await first.open(link)
        await first.finishSaving()

        let second = ReviewDesk(source: SourceInMemory(answer: .success(.fixture(revision: "c41e9b2"))), library: library)
        await second.open(link)
        #expect(second.secondPass != nil)
        second.comment(on: .lines(second.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        second.moveOn()

        #expect(second.review?.pullRequest.head.revision == Revision("c41e9b2"))
        #expect(second.review?.comments.map(\.text) == ["No jitter"])
    }

    @Test func putsBackRemovedComments() async {
        let desk = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: LibraryInMemory())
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
        let desk = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        await desk.open(link)
        desk.comment(on: .lines(desk.review!.passage("src/retry.rs", .new(2))), saying: "No jitter")
        desk.close()

        await desk.open(PullRequestLink(owner: "Acme", repository: "RELAY", number: link.number))

        #expect(desk.review?.comments.count == 1)
        #expect(desk.recentReviews.count == 1)
    }

    /// So that nothing is read twice that didn't change.
    @Test func tellsTheSourceWhichVersionItHas() async {
        let source = SourceWithMemory(answers: [.fixture(), .fixture(revision: "c41e9b2"), .fixture(revision: "c41e9b2")])
        let desk = ReviewDesk(source: source, library: LibraryInMemory())

        await desk.open(link)
        await desk.lookAgain()
        await desk.lookAgain()

        #expect(await source.known.map { $0?.head.revision.description } == [nil, "7d1f0ac", "c41e9b2"])
        #expect(desk.review?.pullRequest.head.revision.description == "7d1f0ac")
        #expect(desk.secondPass?.pullRequest.head.revision == Revision("c41e9b2"))
    }

    /// The library is still being read when the first link is opened, as when revbud starts.
    @Test func waitsForTheLibraryBeforeOpening() async {
        let library = await savedReview()
        let second = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        async let resuming: Void = second.resume()
        async let opening: Void = second.open(link)
        _ = await (resuming, opening)

        #expect(second.review?.comments.count == 1)
    }

    /// The desk no longer has a review that was closed, and its last change may still be on its way.
    @Test func reopensAReviewWithItsLastChange() async {
        let library = LibraryInMemory(isSlow: true)
        let desk = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        await desk.open(link)

        for text in ["One", "Two", "Three"] {
            desk.comment(on: .file("src/retry.rs"), saying: text)
            desk.close()
            await desk.resume()
        }

        #expect(desk.review?.comments.map(\.text) == ["One", "Two", "Three"])
    }

    @Test func keepsAReviewThatCouldNotBeSaved() async {
        let library = LibraryInMemory()
        let desk = ReviewDesk(source: SourceInMemory(answer: .success(.fixture())), library: library)
        await desk.open(link)
        await desk.finishSaving()
        await library.fill()
        desk.comment(on: .file("src/retry.rs"), saying: "Split this")
        await desk.finishSaving()
        #expect(desk.hasUnsavedChanges)

        desk.close()
        await desk.resume()

        #expect(desk.review?.comments.map(\.text) == ["Split this"])
    }
}

@MainActor
struct PostingFromTheDeskTests {
    private struct Poster: ReviewPoster {
        let answer: Result<PostedReview, PostingProblem>
        var gate: Gate?
        func post(_ review: ReviewToPost) async throws(PostingProblem) -> PostedReview {
            await gate?.pass()
            return try answer.get()
        }
    }

    private static let posted = PostedReview(id: 7, page: PullRequest.fixture().link.url)

    private func desk(
        answering answer: Result<PostedReview, PostingProblem>, gate: Gate? = nil,
        library: LibraryInMemory = LibraryInMemory(), conversation: Conversation? = nil
    ) async -> ReviewDesk {
        let desk = ReviewDesk(
            source: SourceInMemory(answer: .success(.fixture()), conversation: conversation), library: library,
            poster: Poster(answer: answer, gate: gate)
        )
        await desk.open(PullRequest.fixture().link)
        desk.comment(on: .file("src/retry.rs"), saying: "Split this")
        return desk
    }

    @Test func neverPostsTheSameCommentTwice() async throws {
        let desk = await desk(answering: .success(Self.posted))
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
        #expect(desk.postingProblem == .mayNotWrite)
        desk.dismissPostingProblem()
        #expect(desk.postingProblem == nil)
    }

    /// It may be on GitHub, so closing a panel must not make it look as if nothing happened.
    @Test func staysInDoubtWithoutAnAnswer() async throws {
        let desk = await desk(answering: .failure(.unanswered))
        let review = try #require(desk.review)

        _ = try? await desk.post(ReviewToPost(review, verdict: .comment, words: ""))
        desk.dismissPostingProblem()
        #expect(desk.postingProblem == .unanswered)
        #expect(desk.review?.unpostedComments.count == 1)
    }

    @Test(arguments: [true, false])
    func postsOnceHoweverOftenItIsAsked(putBack: Bool) async throws {
        let gate = Gate()
        let desk = await desk(answering: .success(Self.posted), gate: gate)
        let toPost = ReviewToPost(try #require(desk.review), verdict: .comment, words: "")

        async let first = desk.post(toPost)
        async let second = desk.post(toPost)
        await gate.waitUntilAsked()
        #expect(desk.isPosting)
        let id = toPost.comments[0].id
        desk.rewrite(id, as: "Rewritten meanwhile")
        if putBack { desk.remove(id) }
        desk.comment(on: .pullRequest, saying: "Written meanwhile")
        await gate.open()

        _ = try await (first, second)
        if putBack { desk.putBackComment() }
        #expect(await gate.asked == 1)
        #expect(!desk.isPosting)
        #expect(desk.review?.unpostedComments.map(\.text) == ["Written meanwhile", "Rewritten meanwhile"])
    }

    @Test func remembersWhatWasPostedAfterTheReviewWasPutAway() async throws {
        let gate = Gate(), library = LibraryInMemory()
        let desk = await desk(answering: .success(Self.posted), gate: gate, library: library)
        let toPost = ReviewToPost(try #require(desk.review), verdict: .comment, words: "")

        async let page = desk.post(toPost)
        await gate.waitUntilAsked()
        desk.close()
        async let saved: Void = desk.finishSaving()
        await gate.open()
        _ = try await page
        await saved

        #expect(desk.review == nil)
        #expect(await library.review(toPost.link)?.unpostedComments.isEmpty == true)
        await desk.open(toPost.link)
        #expect(desk.review?.unpostedComments.isEmpty == true)
    }

    @Test func knowsItsCommentsInWhatGitHubHas() async throws {
        let copy = Message(id: "review 7", author: "ann", text: "Describe it", date: .distantPast, verdict: .comment, review: 7)
        let library = LibraryInMemory()
        let desk = await desk(answering: .success(Self.posted), library: library, conversation: Conversation(messages: [copy]))
        desk.comment(on: .pullRequest, saying: "Describe it")
        _ = try await desk.post(ReviewToPost(try #require(desk.review), verdict: .comment, words: ""))
        await desk.readConversation()
        await desk.finishSaving()

        let whole = try #require(desk.review?.commentsOnTheWhole.first)
        for review in [try #require(desk.review), try #require(await library.review(PullRequest.fixture().link))] {
            #expect(review.comments(shownIn: Conversation(messages: [copy])) == [whole.id])
            #expect(review.comments.count == 2)
        }
    }
}

@MainActor
struct LookingCloserTests {
    /// The comment is on a line that the new diff leaves out. Only the whole file can tell.
    @Test(arguments: ["ok", "gone", nil])
    func findsACommentOutsideTheDiff(line: String?) async throws {
        let old = PullRequest.fixture(worker: "@@ -1,3 +1,3 @@\n ok\n-a\n+b\n c")
        let new = PullRequest.fixture(revision: "new", worker: "@@ -9 +9 @@\n-x\n+y")
        let rest = (2...8).map { "line \($0)" } + ["y", ""]
        let library = LibraryInMemory()
        var review = Review(of: old)
        let id = review.comment(on: review.passage("src/worker.rs", .new(1)), saying: "Hm")!
        try await library.save(review)

        let gate = Gate()
        let texts = line.map { ["src/worker.rs": ([$0] + rest).joined(separator: "\n")] } ?? [:]
        let source = SourceInMemory(answer: .success(new), texts: texts, gate: gate)
        let desk = ReviewDesk(source: source, library: library)
        async let opening: Void = desk.open(old.link)
        await gate.waitUntilAsked()
        #expect(desk.secondPass == nil)
        desk.moveOn()
        #expect(desk.review?.pullRequest == old)
        await gate.open()
        await opening

        guard let line else {
            #expect(desk.problem?.link == old.link)
            #expect(desk.secondPass == nil)
            desk.moveOn()
            #expect(desk.review?.comments == review.comments)
            #expect(desk.review?.pullRequest == old)
            return
        }
        let isThere = line == "ok"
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

/// Holds back GitHub's answer, and counts how often it was asked.
private actor Gate {
    private(set) var asked = 0
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func waitUntilAsked() async {
        let deadline = ContinuousClock.now + .seconds(5)
        while asked == 0, ContinuousClock.now < deadline { await Task.yield() }
        #expect(asked > 0)
    }

    func pass() async {
        asked += 1
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

private struct SourceInMemory: PullRequestSource {
    let answer: Result<PullRequest, PullRequestProblem>
    var texts: [String: String] = [:]
    var conversation: Conversation?
    var gate: Gate?

    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest {
        try answer.get()
    }

    func text(of path: String, in _: PullRequest) async throws(PullRequestProblem) -> String? {
        await gate?.pass()
        return texts[path]
    }

    func conversation(on _: PullRequest) async throws(PullRequestProblem) -> Conversation {
        conversation ?? Conversation()
    }
}

/// Remembers what it was told is known already.
private actor SourceWithMemory: PullRequestSource {
    private var answers: [PullRequest]
    private(set) var known: [PullRequest?] = []

    init(answers: [PullRequest]) { self.answers = answers }

    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest { answers.removeFirst() }

    func pullRequest(at link: PullRequestLink, knowing earlier: PullRequest?) async throws(PullRequestProblem) -> PullRequest {
        known.append(earlier)
        return answers.removeFirst()
    }

    func text(of _: String, in _: PullRequest) async throws(PullRequestProblem) -> String? { nil }
    func conversation(on _: PullRequest) async throws(PullRequestProblem) -> Conversation { Conversation() }
}

private actor LibraryInMemory: ReviewLibrary {
    private var saved: [Review.ID: Review] = [:]
    private let isSlow: Bool
    private var isFull = false

    init(isSlow: Bool = false) { self.isSlow = isSlow }

    /// From now on nothing more can be saved.
    func fill() { isFull = true }

    func reviews() -> [RecentReview] { saved.values.map(RecentReview.init).sorted { $0.openedAt > $1.openedAt } }
    func review(_ id: Review.ID) -> Review? { saved[id] }
    func save(_ review: Review) async throws {
        if isSlow { try await Task.sleep(for: .milliseconds(20)) }
        if isFull { throw CocoaError(.fileWriteOutOfSpace) }
        saved[review.id] = review
    }
    func remove(_ id: Review.ID) { saved[id] = nil }
}
