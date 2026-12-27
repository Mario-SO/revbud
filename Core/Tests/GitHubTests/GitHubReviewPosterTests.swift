import Fixtures
import Foundation
import PullRequests
import Reviews
import Synchronization
import Testing
@testable import GitHub

extension GitHubTests {
    /// Every request here is answered from memory. No test may ever post anything.
    struct GitHubReviewPosterTests {
        private let signedIn = Credentials(login: "ines", token: "ghu_1", expiry: nil, refreshToken: nil)

        @Test func postsEverythingAtOnce() async throws {
            let sent = Mutex<[(url: String, method: String?, body: Data)]>([])
            let poster = poster { request in
                sent.withLock { $0.append((request.url!.host()! + request.url!.path(), request.httpMethod, request.sentBody)) }
                return .json(#"{"id":1,"html_url":"https://github.com/acme/relay/pull/482#pullrequestreview-1"}"#)
            }
            var review = Review(of: .fixture())
            review.comment(on: review.passage("src/worker.rs", .old(11), .new(12)), saying: "Early return")
            review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")

            let posted = try await poster.post(ReviewToPost(review, verdict: .requestChanges, words: "Nearly."))
            #expect(posted.id == 1)
            #expect(posted.page.fragment() == "pullrequestreview-1")

            let request = try #require(sent.withLock { $0.count == 1 ? $0.first : nil })
            #expect(request.url == "api.github.com/repos/acme/relay/pulls/482/reviews")
            #expect(request.method == "POST")
            #expect(try JSONSerialization.jsonObject(with: request.body) as? NSDictionary == [
                "commit_id": review.pullRequest.head.revision.sha, "event": "REQUEST_CHANGES", "body": "Nearly.",
                "comments": [
                    ["path": "src/worker.rs", "body": "Early return", "start_line": 11, "start_side": "LEFT", "line": 12, "side": "RIGHT"],
                    ["path": "src/retry.rs", "body": "No jitter", "line": 2, "side": "RIGHT"],
                ],
            ])
        }

        /// GitHub wants no verdict and no text for a review that has something under lines.
        @Test func postsCommentsAlone() async throws {
            let sent = Mutex<[Data]>([])
            let poster = poster { request in
                sent.withLock { $0.append(request.sentBody) }
                return .json("not what was expected")
            }
            var review = Review(of: .fixture())
            review.comment(on: review.passage("src/retry.rs", .new(2)), saying: "No jitter")

            // It was posted, however strange the answer.
            let posted = try await poster.post(ReviewToPost(review, verdict: .comment, words: ""))
            #expect(posted == PostedReview(id: nil, page: review.id.url))
            let bodies = sent.withLock { $0 }
            #expect(bodies.count == 1)
            let body = try #require(bodies.first)
            #expect(try JSONSerialization.jsonObject(with: body) as? NSDictionary == [
                "commit_id": review.pullRequest.head.revision.sha, "event": "COMMENT", "body": "",
                "comments": [["path": "src/retry.rs", "body": "No jitter", "line": 2, "side": "RIGHT"]],
            ])
        }

        @Test(arguments: [
            (403, "{}", PostingProblem.mayNotWrite), (404, "{}", .mayNotWrite), (502, "", .unanswered),
            (422, #"{"message":"Unprocessable Entity","errors":["Can not approve your own pull request"]}"#,
             .refused("Can not approve your own pull request")),
            (422, #"{"message":"Validation Failed","errors":[{"code":"custom","message":"line must be part of the diff"}]}"#,
             .refused("line must be part of the diff")),
        ])
        func explainsWhyNothingWasPosted(status: Int, body: String, problem: PostingProblem) async {
            let poster = poster { _ in .init(status: status, body: body) }
            await #expect(throws: problem) {
                try await poster.post(ReviewToPost(Review(of: .fixture()), verdict: .approve, words: ""))
            }
        }

        private func poster(answering answer: @escaping (URLRequest) -> StubbedGitHub.Response) -> GitHubReviewPoster {
            let session = StubbedGitHub.session(answering: answer)
            return GitHubReviewPoster(session: session, account: GitHubAccount(nil, session: session, store: MemoryStore(signedIn)))
        }
    }

    struct GitHubWaitingListTests {
        @Test func listsEachPullRequestOnce() async throws {
            let row = { (number: Int) in #"""
                {"number":\#(number),"title":"Fix","isDraft":false,"updatedAt":"2026-12-02T10:00:00Z","additions":3,"deletions":1,
                 "reviewDecision":"CHANGES_REQUESTED","author":{"login":"ines"},"repository":{"name":"relay","owner":{"login":"acme"}},
                 "commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"FAILURE"}}}]}}
                """# }
            // The last one is what GitHub sends for something it won't show.
            let session = StubbedGitHub.session { _ in
                .json(#"{"data":{"toReview":{"nodes":[\#(row(1))]},"opened":{"nodes":[\#(row(1)),\#(row(2)),{}]}},"errors":[{"message":"x"}]}"#)
            }
            let signedIn = Credentials(login: "ines", token: "ghu_1", expiry: nil, refreshToken: nil)
            let account = GitHubAccount(nil, session: session, store: MemoryStore(signedIn))
            let list = try await GitHubWaitingList(session: session, account: account).waitingList()

            #expect(list.toReview.map(\.link.number) == [1])
            #expect(list.opened.map(\.link.number) == [2])
            #expect(list.toReview.first?.checks == .failed)
            #expect(list.toReview.first?.decision == .changesRequested)
        }
    }
}
