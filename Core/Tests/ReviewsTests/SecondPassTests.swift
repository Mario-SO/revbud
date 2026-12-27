import Fixtures
import PullRequests
import Reviews
import Testing

struct SecondPassTests {
    private static let newRevision = "c41e9b20000000000000000000000000000000bb"

    @Test func needsANewRevision() {
        let review = Review(of: .fixture())

        #expect(SecondPass(over: review, at: .fixture()) == nil)
    }

    @Test func tellsChangedCodeFromCodeThatOnlyMoved() throws {
        var review = Review(of: .fixture())
        let edited = review.comment(on: review.passage("src/worker.rs", .new(13)), saying: "Early return")!
        let skipped = review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")!

        let latest = PullRequest.fixture(
            revision: Self.newRevision,
            worker: PullRequest.workerPatch.replacing("send(&body).await?;", with: "send(&body).await;"),
            retry: "@@ -0,0 +1,4 @@\n+use std::time::Duration;\n+pub fn next(&mut self) -> Duration {\n"
                + "+    self.base * 2u32.pow(self.attempt)\n+}"
        )
        let pass = try #require(SecondPass(over: review, at: latest))

        #expect(pass.outcomes[edited] == .changed)
        guard case .untouched(let moved) = pass.outcomes[skipped] else {
            Issue.record("Expected the skipped comment to be found again")
            return
        }
        #expect(moved.newNumbers == 3...3)
    }

    @Test func followsARenamedFile() throws {
        var review = Review(of: .fixture())
        let id = review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")!

        let pass = try #require(SecondPass(over: review, at: PullRequest(
            link: review.id, title: "", author: "",
            base: review.pullRequest.base,
            head: Branch(name: "retry-deliveries", revision: Revision(Self.newRevision)),
            files: [.fixture("src/backoff.rs", previousPath: "src/retry.rs", patch: PullRequest.retryPatch)]
        )))

        guard case .untouched(let passage) = pass.outcomes[id] else {
            Issue.record("Expected the comment to follow the file")
            return
        }
        #expect(passage.path == "src/backoff.rs")
    }

    /// Unchanged lines drop out of a diff when the edits around them move.
    @Test func doesNotCallMissingContextChanged() {
        var review = Review(of: .fixture())
        let id = review.comment(on: review.passage("src/worker.rs", .new(15)), saying: "Why Ok?")!
        let latest = PullRequest.fixture(revision: Self.newRevision, worker: "@@ -10 +10 @@\n-a\n+b")

        #expect(SecondPass(over: review, at: latest)?.outcomes[id] == .unclear)
    }

    @Test func doesNotGuessWhenThePatchIsMissing() {
        var review = Review(of: .fixture())
        let id = review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")!
        let latest = PullRequest.fixture(revision: Self.newRevision, retry: "")

        #expect(SecondPass(over: review, at: latest)?.outcomes[id] == .unclear)
    }

    @Test func movingOnKeepsOnlyWhatIsStillThere() throws {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .new(13)), saying: "Early return")
        review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")

        let latest = PullRequest.fixture(
            revision: Self.newRevision,
            worker: PullRequest.workerPatch.replacing("&body", with: "body.clone()")
        )
        review.moveOn(from: try #require(SecondPass(over: review, at: latest)))

        #expect(review.comments.map(\.text) == ["No jitter"])
        #expect(review.pullRequest.head.revision == Revision(Self.newRevision))
    }
}
