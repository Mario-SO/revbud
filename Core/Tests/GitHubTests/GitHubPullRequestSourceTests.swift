import Foundation
import GitHub
import PullRequests
import Testing

@Suite(.serialized)
struct GitHubPullRequestSourceTests {
    private let link = PullRequestLink(owner: "acme", repository: "relay", number: 7)

    @Test func readsTheFilesFromTheDiff() async throws {
        let source = StubbedGitHub.source { request in
            switch (request.url!.host()!, request.url!.path()) {
            case ("github.com", "/acme/relay/compare/000...abc.diff"): .init(body: Self.diff)
            case ("api.github.com", "/repos/acme/relay/pulls/7"): .json(Self.pullRequest(files: 1))
            default: .init(status: 500)
            }
        }

        let pullRequest = try await source.pullRequest(at: link)

        #expect(pullRequest.title == "Retry")
        #expect(pullRequest.files.first?.hunks.first?.lines == [.removed("a", old: 1), .added("b", new: 1)])
    }

    @Test(arguments: [
        StubbedGitHub.Response(status: 429),
        .init(body: "<html>"),
        .init(body: diff + diff),
        .init(body: diff.replacing("+b", with: "+b\n+c").replacing("+1 @@", with: "+1,2 @@")),
    ])
    fileprivate func listsTheFilesWhenTheDiffIsNoUse(_ diff: StubbedGitHub.Response) async throws {
        let source = StubbedGitHub.source { request in
            if request.url!.host() == "github.com" { return diff }
            return request.url!.path().hasSuffix("/files")
                ? .json(#"[{"filename":"listed.txt","status":"added","additions":1,"deletions":1}]"#)
                : .json(Self.pullRequest(files: 1))
        }

        #expect(try await source.pullRequest(at: link).files.map(\.path) == ["listed.txt"])
    }

    @Test func buildsAPullRequestFromTheList() async throws {
        let source = StubbedGitHub.source { request in
            request.url!.path().hasSuffix("/files")
                ? .json(#"[{"filename":"a.txt","status":"modified","additions":1,"deletions":1,"patch":"@@ -1 +1 @@\n-a\n+b"}]"#)
                : .json(Self.pullRequest(files: 1))
        }

        let pullRequest = try await source.pullRequest(at: link)

        #expect(pullRequest.title == "Retry")
        #expect(pullRequest.head == Branch(name: "retry", revision: Revision("abc")))
        #expect(pullRequest.files.first?.hunks.first?.lines == [.removed("a", old: 1), .added("b", new: 1)])
        #expect(pullRequest.missingFileCount == 0)
    }

    @Test func admitsWhenFilesOrLinesAreMissing() async throws {
        let source = StubbedGitHub.source { request in
            request.url!.path().hasSuffix("/files")
                ? .json(#"[{"filename":"a.txt","status":"modified","additions":9,"deletions":1,"patch":"@@ -1 +1 @@\n-a\n+b"}]"#)
                : .json(Self.pullRequest(files: 4))
        }

        let pullRequest = try await source.pullRequest(at: link)

        #expect(pullRequest.files.first?.content == .unavailable)
        #expect(pullRequest.missingFileCount == 3)
    }

    @Test func explainsFailures() async {
        await expect(.notFound, from: .init(status: 404))
        await expect(.rateLimited(until: Date(timeIntervalSince1970: 1_800_000_000)), from: .init(
            status: 403, headers: ["x-ratelimit-remaining": "0", "x-ratelimit-reset": "1800000000"]
        ))
        await expect(.unexpected("GitHub answered with status 500."), from: .init(status: 500))
    }

    private func expect(_ problem: PullRequestProblem, from response: StubbedGitHub.Response) async {
        let source = StubbedGitHub.source { _ in response }
        await #expect(throws: problem) { try await source.pullRequest(at: link) }
    }

    private static let diff = """
        diff --git a/a.txt b/a.txt
        index 7898192..6178079 100644
        --- a/a.txt
        +++ b/a.txt
        @@ -1 +1 @@
        -a
        +b

        """

    private static func pullRequest(files: Int) -> String {
        """
        {"title":"Retry","user":{"login":"ines"},"changed_files":\(files),"additions":1,"deletions":1,
         "base":{"ref":"main","sha":"000"},"head":{"ref":"retry","sha":"abc"}}
        """
    }
}

/// Answers requests from memory, so these tests never touch the network.
private final class StubbedGitHub: URLProtocol {
    struct Response: Sendable {
        var status = 200
        var headers: [String: String] = [:]
        var body = "{}"

        static func json(_ body: String) -> Response { Response(body: body) }
    }

    nonisolated(unsafe) private static var answer: (URLRequest) -> Response = { _ in Response() }

    static func source(answering answer: @escaping (URLRequest) -> Response) -> GitHubPullRequestSource {
        self.answer = answer
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubbedGitHub.self]
        return GitHubPullRequestSource(session: URLSession(configuration: configuration))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let response = Self.answer(request)
        let head = HTTPURLResponse(
            url: request.url!, statusCode: response.status, httpVersion: nil, headerFields: response.headers
        )!
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(response.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
