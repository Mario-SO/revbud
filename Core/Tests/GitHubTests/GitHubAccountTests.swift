import Accounts
import Foundation
@testable import GitHub
import PullRequests
import Synchronization
import Testing

extension GitHubTests {
    struct GitHubAccountTests {
        private let link = PullRequestLink(owner: "acme", repository: "relay", number: 7)

        @Test func signsInOnceTheCodeIsEntered() async throws {
            let store = MemoryStore()
            let polls = Mutex(0), waits = Mutex<[Duration]>([])
            let account = account(store, wait: { duration in waits.withLock { $0.append(duration) } }) { request in
                switch request.url!.path() {
                case "/login/device/code": .json(Self.code())
                case "/user": .json(#"{"login":"ines"}"#)
                default:
                    switch polls.withLock({ $0 += 1; return $0 }) {
                    case 1: .json(#"{"error":"authorization_pending"}"#)
                    case 2: .json(#"{"error":"slow_down","interval":10}"#)
                    default: .json(#"{"access_token":"ghu_1","expires_in":28800,"refresh_token":"ghr_1"}"#)
                    }
                }
            }

            #expect(try await account.begin().text == "WDJB-MJHT")
            #expect(try await account.finish().name == "ines")
            #expect(waits.withLock { $0 } == [.seconds(5), .seconds(5), .seconds(10)])
            #expect(await account.token() == "ghu_1")
            #expect(store.credentials?.refreshToken == "ghr_1")
        }

        @Test func usesATokenThePersonMade() async throws {
            let store = MemoryStore()
            let session = StubbedGitHub.session { request in
                request.value(forHTTPHeaderField: "Authorization") == "Bearer github_pat_1"
                    ? .json(#"{"login":"ines"}"#) : .init(status: 401)
            }
            let account = GitHubAccount(nil, session: session, store: store)

            for bad in ["", "two words", "github_pat_2"] {
                await #expect(throws: SignInProblem.tokenRefused) { try await account.use(token: bad) }
            }
            #expect(store.credentials == nil)

            #expect(try await account.use(token: " github_pat_1\n").name == "ines")
            #expect(await account.token() == "github_pat_1")
        }

        @Test func asksForATokenThatOnlyReads() {
            let page = GitHubAccount(nil, session: .shared, store: MemoryStore()).tokenPage(for: "acme", canPost: false).absoluteString

            #expect(page.contains("contents=read&pull_requests=read&actions=read&statuses=read&target_name=acme"))
            #expect(!page.contains("write"))
        }

        @Test func asksToWriteOnlyWhereReviewsGo() {
            let page = GitHubAccount(nil, session: .shared, store: MemoryStore()).tokenPage(for: nil, canPost: true).absoluteString

            #expect(page.contains("pull_requests=write"))
            #expect(page.split(separator: "write").count == 2)
        }

        @Test func explainsWhyItStopped() async throws {
            for (error, problem) in [("access_denied", SignInProblem.refused), ("expired_token", .codeExpired)] {
                let account = account(MemoryStore()) { request in
                    request.url!.path() == "/login/device/code" ? .json(Self.code()) : .json(#"{"error":"\#(error)"}"#)
                }
                _ = try await account.begin()
                await #expect(throws: problem) { try await account.finish() }
            }
        }

        @Test func sendsNobodyToAnotherSite() async {
            let account = account(MemoryStore()) { _ in .json(Self.code(page: "https://github.example.com/login")) }
            await #expect(throws: SignInProblem.self) { try await account.begin() }
        }

        @Test func renewsOnceForEveryoneWhoAsks() async {
            let store = MemoryStore(Credentials(login: "ines", token: "old", expiry: .now, refreshToken: "ghr_1"))
            let renewals = Mutex(0)
            let account = account(store) { _ in
                renewals.withLock { $0 += 1 }
                return .json(#"{"access_token":"new","expires_in":28800,"refresh_token":"ghr_2"}"#)
            }

            async let first = account.token()
            async let second = account.token()

            #expect(await [first, second] == ["new", "new"])
            #expect(renewals.withLock { $0 } == 1)
            #expect(store.credentials?.refreshToken == "ghr_2")
        }

        @Test func signsOutWhenItCannotBeRenewed() async {
            let store = MemoryStore(Credentials(login: "ines", token: "old", expiry: .now, refreshToken: "ghr_1"))
            let account = account(store) { _ in .json(#"{"error":"bad_refresh_token"}"#) }

            #expect(await account.token() == nil)
            #expect(await account.current() == nil)
            #expect(store.credentials == nil)
        }

        @Test func readsAPrivatePullRequestThroughTheAPIOnly() async throws {
            let hosts = Mutex<Set<String>>([])
            let session = StubbedGitHub.session { request in
                hosts.withLock { _ = $0.insert(request.url!.host()!) }
                guard request.value(forHTTPHeaderField: "Authorization") == "Bearer ghu_1" else { return .init(status: 404) }

                return switch request.url!.path() {
                case "/repos/acme/relay/pulls/7": .json(GitHubPullRequestSourceTests.pullRequest(files: 1))
                case "/repos/acme/relay/compare/000...abc" where
                    request.value(forHTTPHeaderField: "Accept") == "application/vnd.github.diff":
                    .init(body: GitHubPullRequestSourceTests.diff)
                default: .init(status: 500)
                }
            }
            let account = GitHubAccount(Self.registration, session: session, store: MemoryStore(Self.signedIn))

            let pullRequest = try await GitHubPullRequestSource(session: session, account: account).pullRequest(at: link)

            #expect(pullRequest.files.map(\.path) == ["a.txt"])
            #expect(hosts.withLock { $0 } == ["api.github.com"])
        }

        @Test func followsARenamedRepositoryWithoutTellingOthersTheToken() async throws {
            let answers = Mutex<[String: String?]>([:])
            let session = StubbedGitHub.session { request in
                let url = request.url!
                answers.withLock { $0[url.host()! + url.path()] = request.value(forHTTPHeaderField: "Authorization") }
                return switch url.path() {
                case "/repos/acme/relay/pulls/7":
                    .init(status: 301, headers: ["Location": "https://api.github.com/repositories/1/pulls/7"])
                case "/repos/acme/relay/compare/000...abc":
                    .init(status: 302, headers: ["Location": "https://example.com/diff"])
                case "/diff": .init(body: GitHubPullRequestSourceTests.diff)
                default: .json(GitHubPullRequestSourceTests.pullRequest(files: 1))
                }
            }
            let account = GitHubAccount(Self.registration, session: session, store: MemoryStore(Self.signedIn))

            _ = try await GitHubPullRequestSource(session: session, account: account).pullRequest(at: link)

            #expect(answers.withLock { $0["api.github.com/repositories/1/pulls/7"] } == "Bearer ghu_1")
            #expect(answers.withLock { $0["example.com/diff"] } == .some(nil))
        }

        @Test func signsOutWhenGitHubRefusesTheToken() async {
            let session = StubbedGitHub.session { _ in .init(status: 401) }
            let account = GitHubAccount(Self.registration, session: session, store: MemoryStore(Self.signedIn))
            let source = GitHubPullRequestSource(session: session, account: account)

            await #expect(throws: PullRequestProblem.signInExpired) { try await source.pullRequest(at: link) }
            #expect(await account.current() == nil)
        }

        private static let registration = GitHubAccount.Registration(clientID: "Iv1", name: "revbud")
        private static let signedIn = Credentials(login: "ines", token: "ghu_1", expiry: nil, refreshToken: nil)

        private static func code(page: String = "https://github.com/login/device") -> String {
            #"{"device_code":"d","user_code":"WDJB-MJHT","verification_uri":"\#(page)","expires_in":900,"interval":5}"#
        }

        private func account(
            _ store: MemoryStore,
            wait: @escaping @Sendable (Duration) async throws -> Void = { _ in },
            answering answer: @escaping (URLRequest) -> StubbedGitHub.Response
        ) -> GitHubAccount {
            GitHubAccount(Self.registration, session: StubbedGitHub.session(answering: answer), store: store, wait: wait)
        }
    }
}

final class MemoryStore: SecretStore {
    private let secret: Mutex<Data?>

    init(_ credentials: Credentials? = nil) {
        secret = Mutex(credentials.flatMap { try? JSONEncoder().encode($0) })
    }

    var credentials: Credentials? { read().flatMap { try? JSONDecoder().decode(Credentials.self, from: $0) } }

    func read() -> Data? { secret.withLock { $0 } }
    func write(_ new: Data) -> Bool { secret.withLock { $0 = new }; return true }
    func delete() { secret.withLock { $0 = nil } }
}
