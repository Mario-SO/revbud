import Foundation
import PullRequests
import Synchronization
import Testing
@testable import GitHub

extension GitHubTests {
    /// GitHub is asked for no more than is needed, and only the API ever gets the token.
    struct GitHubAskingLessTests {
        private final class Asked: Sendable {
            private let requests = Mutex<[(address: String, token: String?)]>([])

            var all: [(address: String, token: String?)] { requests.withLock { $0 } }
            func note(_ address: String, _ token: String?) { requests.withLock { $0.append((address, token)) } }
        }

        private let link = PullRequestLink(owner: "acme", repository: "relay", number: 7)
        private let asked = Asked()

        private var addresses: [String] { asked.all.map(\.address) }

        private func source(
            isSignedIn: Bool = false, answering answer: @escaping (_ address: String) -> StubbedGitHub.Response
        ) -> GitHubPullRequestSource {
            let session = StubbedGitHub.session { [asked] request in
                let address = request.url!.host()! + request.url!.path()
                asked.note(address, request.value(forHTTPHeaderField: "Authorization"))
                return answer(address)
            }
            guard isSignedIn else { return GitHubPullRequestSource(session: session) }
            let signedIn = Credentials(login: "ines", token: "ghu_1", expiry: nil, refreshToken: nil)
            return GitHubPullRequestSource(session: session, account: GitHubAccount(nil, session: session, store: MemoryStore(signedIn)))
        }

        private func answer(visibility: String = "PUBLIC", author: String = #"{"__typename":"User","login":"ines"}"#, state: String = "OPEN") -> String {
            #"""
            {"data":{"repository":{"visibility":"\#(visibility)","pullRequest":{"title":"Retry","body":"","state":"\#(state)","isDraft":false,
             "changedFiles":1,"additions":1,"deletions":1,"author":\#(author),"baseRefName":"main","baseRefOid":"000",
             "headRefName":"retry","headRefOid":"abc"}}}}
            """#
        }

        // MARK: What is known already

        @Test func keepsTheFilesWhileBothCommitsAreTheSame() async throws {
            let source = source { address in
                address.hasSuffix(".diff") ? .init(body: GitHubPullRequestSourceTests.diff)
                    : .json(GitHubPullRequestSourceTests.pullRequest(files: 1))
            }
            let first = try await source.pullRequest(at: link)
            let before = addresses.count

            #expect(try await source.pullRequest(at: link, knowing: first) == first)
            #expect(addresses.dropFirst(before) == ["api.github.com/repos/acme/relay/pulls/7"])
        }

        @Test func asksForNoListThatIsEmptyRightAfterOpening() async throws {
            let source = source { address in
                if address.hasSuffix(".diff") { return .init(body: GitHubPullRequestSourceTests.diff) }
                if address.hasSuffix("/pulls/7") {
                    let quiet = GitHubPullRequestSourceTests.pullRequest(files: 1).replacing("{", with: #"{"comments":0,"review_comments":0,"#, maxReplacements: 1)
                    return .json(quiet)
                }
                return .json(address.hasSuffix("/status") ? #"{"statuses":[]}"# : address.hasSuffix("/check-runs") ? #"{"check_runs":[]}"# : "[]")
            }
            let lists: Set = ["api.github.com/repos/acme/relay/issues/7/comments", "api.github.com/repos/acme/relay/pulls/7/comments"]
            let pullRequest = try await source.pullRequest(at: link)

            _ = try await source.conversation(on: pullRequest)
            #expect(lists.isDisjoint(with: addresses))
            #expect(addresses.contains("api.github.com/repos/acme/relay/pulls/7/reviews"))

            // Someone may have written by now.
            _ = try await source.conversation(on: pullRequest)
            #expect(lists.isSubset(of: addresses))
        }

        @Test func takesWhatElseIsNewFromGitHub() async throws {
            let source = source { _ in .json(GitHubPullRequestSourceTests.pullRequest(files: 1)) }
            let earlier = PullRequest(
                link: link, title: "Old title", author: "ines", base: Branch(name: "main", revision: Revision("000")),
                head: Branch(name: "retry", revision: Revision("abc")), files: UnifiedDiff.files(in: GitHubPullRequestSourceTests.diff)!
            )
            #expect(try await source.pullRequest(at: link, knowing: earlier).title == "Retry")
        }

        @Test(arguments: [
            // Another base, another head, and files that GitHub once sent without their lines.
            ("111", "abc", ChangedFile.Content.hunks([])), ("000", "def", .hunks([])), ("000", "abc", .unavailable),
        ])
        func readsTheFilesAgainOtherwise(base: String, head: String, content: ChangedFile.Content) async throws {
            let source = source { address in
                address.hasSuffix(".diff") ? .init(body: GitHubPullRequestSourceTests.diff)
                    : .json(GitHubPullRequestSourceTests.pullRequest(files: 1))
            }
            let files = UnifiedDiff.files(in: GitHubPullRequestSourceTests.diff)!
            let bare = ChangedFile(path: "a.txt", additions: 1, deletions: 1, content: content)
            let earlier = PullRequest(
                link: link, title: "Retry", author: "ines", base: Branch(name: "main", revision: Revision(base)),
                head: Branch(name: "retry", revision: Revision(head)), files: content == .unavailable ? [bare] : files
            )
            #expect(try await source.pullRequest(at: link, knowing: earlier).files == files)
            #expect(addresses.contains("github.com/acme/relay/compare/000...abc.diff"))
        }

        /// GitHub allows its answers to be used again for a minute, and a push can come within it.
        @Test func neverTakesAnOldAnswerForNews() async throws {
            let policies = Mutex<[String: URLRequest.CachePolicy]>([:])
            let session = StubbedGitHub.session { request in
                policies.withLock { $0[request.url!.lastPathComponent] = request.cachePolicy }
                return request.url!.host() == "github.com" ? .init(body: GitHubPullRequestSourceTests.diff)
                    : request.url!.lastPathComponent == "7" ? .json(GitHubPullRequestSourceTests.pullRequest(files: 1)) : .json("[]")
            }
            let source = GitHubPullRequestSource(session: session)
            let pullRequest = try await source.pullRequest(at: link)
            _ = try await source.conversation(on: pullRequest)
            _ = try await source.text(of: "a.txt", in: pullRequest)

            #expect(policies.withLock { $0["7"] } == .reloadRevalidatingCacheData)
            #expect(policies.withLock { $0["comments"] } == .reloadRevalidatingCacheData)
            // It is named by its commit, so it can't get old.
            #expect(policies.withLock { $0["a.txt"] } == .returnCacheDataElseLoad)
        }

        @Test func keepsAnswersInMemoryOnly() {
            #expect(URLSession.withoutTraces.configuration.urlCache?.diskCapacity == 0)
        }

        @Test func forgetsAnswersWhenSigningOut() async throws {
            let session = StubbedGitHub.session { _ in .init() }
            let request = URLRequest(url: URL(string: "https://api.github.com/repos/acme/relay/pulls/7")!)
            let answer = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Cache-Control": "max-age=60"])!
            let cache = try #require(session.configuration.urlCache)
            cache.storeCachedResponse(CachedURLResponse(response: answer, data: Data("{}".utf8)), for: request)
            #expect(cache.currentMemoryUsage > 0)

            await GitHubAccount(nil, session: session, store: MemoryStore()).signOut()
            #expect(cache.cachedResponse(for: request) == nil)
        }

        // MARK: With an account

        @Test func readsPublicCodeFromTheWebsiteWithoutTheToken() async throws {
            let source = source(isSignedIn: true) { [answer = answer()] address in
                switch address {
                case "api.github.com/graphql": .json(answer)
                case "github.com/acme/relay/compare/000...abc.diff": .init(body: GitHubPullRequestSourceTests.diff)
                case "raw.githubusercontent.com/acme/relay/abc/a.txt": .init(body: "b\n")
                default: .init(status: 500)
                }
            }
            let pullRequest = try await source.pullRequest(at: link)
            #expect(pullRequest.files.map(\.path) == ["a.txt"])
            #expect(try await source.text(of: "a.txt", in: pullRequest) == "b\n")

            #expect(addresses == [
                "api.github.com/graphql", "github.com/acme/relay/compare/000...abc.diff", "raw.githubusercontent.com/acme/relay/abc/a.txt",
            ])
            #expect(asked.all.map(\.token) == ["Bearer ghu_1", nil, nil])
        }

        @Test(arguments: ["PRIVATE", "INTERNAL"])
        func neverAsksTheWebsiteForPrivateCode(visibility: String) async throws {
            let source = source(isSignedIn: true) { [answer = answer(visibility: visibility)] address in
                switch address {
                case "api.github.com/graphql": .json(answer)
                case "api.github.com/repos/acme/relay/compare/000...abc": .init(body: GitHubPullRequestSourceTests.diff)
                case "api.github.com/repos/acme/relay/contents/a.txt": .init(body: "b\n")
                default: .init(status: 500)
                }
            }
            let pullRequest = try await source.pullRequest(at: link)
            #expect(try await source.text(of: "a.txt", in: pullRequest) == "b\n")
            #expect(asked.all.allSatisfy { $0.address.hasPrefix("api.github.com/") && $0.token != nil })
        }

        /// As after a start, when a saved review is shown before GitHub was asked about it.
        @Test func takesARepositoryForPrivateUntilToldOtherwise() async throws {
            let source = source(isSignedIn: true) { _ in .init(body: "b\n") }
            let saved = PullRequest(
                link: link, title: "", author: "", base: Branch(name: "main", revision: Revision("000")),
                head: Branch(name: "retry", revision: Revision("abc")), files: []
            )
            _ = try await source.text(of: "a.txt", in: saved)
            #expect(addresses == ["api.github.com/repos/acme/relay/contents/a.txt"])
        }

        @Test func asksTheAPIWhereTheWebsiteIsNoUse() async throws {
            let source = source(isSignedIn: true) { [answer = answer()] address in
                switch address {
                case "api.github.com/graphql": .json(answer)
                case "api.github.com/repos/acme/relay/compare/000...abc": .init(body: GitHubPullRequestSourceTests.diff)
                case "api.github.com/repos/acme/relay/contents/a.txt": .init(body: "b\n")
                default: .init(status: 429)
                }
            }
            let pullRequest = try await source.pullRequest(at: link)
            #expect(pullRequest.files.map(\.path) == ["a.txt"])
            #expect(try await source.text(of: "a.txt", in: pullRequest) == "b\n")
        }

        @Test(arguments: [
            (#"{"__typename":"User","login":"ines"}"#, "OPEN", "ines", PullRequest.State.open),
            (#"{"__typename":"Bot","login":"dependabot"}"#, "MERGED", "dependabot[bot]", .merged),
            (#"{"__typename":"Bot","login":"copilot-swe-agent"}"#, "CLOSED", "Copilot", .closed),
            ("null", "OPEN", "ghost", .open),
        ])
        func namesPeopleAsTheRESTAPIDoes(author: String, state: String, name: String, expected: PullRequest.State) async throws {
            let source = source(isSignedIn: true) { [answer = answer(author: author, state: state)] address in
                address == "api.github.com/graphql" ? .json(answer) : .init(body: GitHubPullRequestSourceTests.diff)
            }
            let pullRequest = try await source.pullRequest(at: link)
            #expect(pullRequest.author == name)
            #expect(pullRequest.state == expected)
        }

        /// Half an answer could name the wrong author, so the REST API is asked instead.
        @Test func asksTheRESTAPIWhenAnythingIsRefused() async throws {
            let refused = String(answer(author: "null").dropLast()) + #","errors":[{"message":"No","path":["repository"]}]}"#
            let source = source(isSignedIn: true) { address in
                switch address {
                case "api.github.com/graphql": .json(refused)
                case "api.github.com/repos/acme/relay/pulls/7": .json(GitHubPullRequestSourceTests.pullRequest(files: 1))
                default: .init(body: GitHubPullRequestSourceTests.diff)
                }
            }
            #expect(try await source.pullRequest(at: link).author == "ines")
        }
    }
}
