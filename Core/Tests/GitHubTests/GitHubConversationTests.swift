import Foundation
import PullRequests
import Testing
@testable import GitHub

extension GitHubTests {
    struct GitHubConversationTests {
        private let pullRequest = PullRequest(
            link: PullRequestLink(owner: "acme", repository: "relay", number: 7), title: "", author: "ines",
            base: Branch(name: "main", revision: Revision("base")), head: Branch(name: "fix", revision: Revision("head")), files: []
        )

        @Test func gathersWhatWasSaid() async throws {
            let source = StubbedGitHub.source { request in
                switch request.url!.path {
                case "/repos/acme/relay/issues/7/comments":
                    .json(#"[{"id":1,"user":{"login":"bo","type":"User"},"body":"Why?","created_at":"2026-12-02T10:00:00Z"}]"#)
                case "/repos/acme/relay/pulls/7/reviews":
                    .json(#"""
                    [{"id":2,"user":{"login":"ann"},"body":"","state":"APPROVED","submitted_at":"2026-12-01T10:00:00Z"},
                     {"id":3,"user":{"login":"ann"},"body":"","state":"COMMENTED","submitted_at":"2026-12-03T10:00:00Z"}]
                    """#)
                case "/repos/acme/relay/pulls/7/comments":
                    .json(#"""
                    [{"id":10,"user":{"login":"lint[bot]","type":"Bot"},"body":"Unused","created_at":"2026-12-01T10:00:00Z",
                      "path":"a.rs","line":4,"original_line":3,"side":"RIGHT","subject_type":"line","commit_id":"head","pull_request_review_id":2},
                     {"id":11,"user":{"login":"ines"},"body":"Gone","created_at":"2026-12-01T11:00:00Z",
                      "path":"a.rs","line":4,"side":"RIGHT","in_reply_to_id":10,"commit_id":"head"},
                     {"id":12,"user":{"login":"bo"},"body":"Old","created_at":"2026-12-01T12:00:00Z",
                      "path":"b.rs","line":null,"original_line":9,"side":"LEFT","subject_type":"line","commit_id":"head"},
                     {"id":13,"user":{"login":"bo"},"body":"Split","created_at":"2026-12-01T12:00:00Z",
                      "path":"b.rs","line":null,"subject_type":"file","commit_id":"head"}]
                    """#)
                case "/repos/acme/relay/commits/head/check-runs":
                    .json(#"""
                    {"check_runs":[{"name":"Tests","status":"completed","conclusion":"success","html_url":"https://github.com/x","output":{"title":null}},
                                   {"name":"Lint","status":"completed","conclusion":"failure","html_url":"","output":{"title":"2 problems"}}]}
                    """#)
                case "/repos/acme/relay/commits/head/status":
                    .json(#"{"statuses":[{"context":"cla","state":"pending","description":"Not signed","target_url":null}]}"#)
                default: .init(status: 404)
                }
            }
            let conversation = try await source.conversation(on: pullRequest)

            #expect(conversation.messages.map(\.author) == ["ann", "bo"])
            #expect(conversation.messages.first?.verdict == .approve)
            #expect(conversation.discussions.map(\.position) == [.new(4), nil, nil])
            #expect(conversation.discussions.map(\.firstPosition) == [.new(3), .old(9), nil])
            #expect(conversation.discussions[0].messages[0].review == 2)
            #expect(conversation.messages[0].review == 2)
            #expect(conversation.messages[1].review == nil)
            #expect(conversation.reader == nil)
            #expect(conversation.discussions.map(\.isOutdated) == [false, true, false])
            #expect(conversation.discussions[0].messages.map(\.text) == ["Unused", "Gone"])
            #expect(conversation.discussions[0].messages[0].isBot)
            #expect(conversation.discussions[0].messages[0].author == "lint")
            #expect(conversation.checks?.map(\.name) == ["Lint", "cla", "Tests"])
            #expect(conversation.checks?.first == Check(name: "Lint", state: .failed, detail: "2 problems"))
        }

        /// A token someone made themselves can never read checks.
        @Test func readsWorkflowsWhereChecksAreClosed() async throws {
            let source = StubbedGitHub.source { request in
                switch request.url!.lastPathComponent {
                case "check-runs": .init(status: 403)
                case "status": .init(status: 403)
                case "runs": .json(#"{"workflow_runs":[{"name":"CI","status":"in_progress","conclusion":null,"html_url":"https://github.com/x"}]}"#)
                default: .json("[]")
                }
            }
            #expect(try await source.conversation(on: pullRequest).checks?.map(\.state) == [.running])
        }

        @Test func saysWhenNoChecksCanBeSeen() async throws {
            let source = StubbedGitHub.source { request in
                request.url!.path.hasSuffix("comments") || request.url!.path.hasSuffix("reviews") ? .json("[]") : .init(status: 403)
            }
            #expect(try await source.conversation(on: pullRequest).checks == nil)
        }

        /// The website has it without counting it as a request.
        @Test func readsAWholeFile() async throws {
            let source = StubbedGitHub.source { request in
                request.url!.absoluteString == "https://raw.githubusercontent.com/acme/relay/head/src/a%20b%23.rs"
                    ? .json("one\ntwo\n") : .init(status: 404)
            }
            #expect(try await source.text(of: "src/a b#.rs", in: pullRequest) == "one\ntwo\n")
        }

        @Test func aFileWithAZeroByteIsNoText() async throws {
            let source = StubbedGitHub.source { _ in .json("a\0b") }
            #expect(try await source.text(of: "a.bin", in: pullRequest) == nil)
        }
    }
}
