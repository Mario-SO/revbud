import Accounts
import Foundation

/// Signs in to GitHub with a code typed in the browser, or with a token the person made, and
/// keeps the sign-in fresh. No other module gets to see the token.
public actor GitHubAccount: SignIn {
    /// revbud as GitHub knows it. Neither value is secret, and there is no client secret.
    public struct Registration: Sendable {
        let clientID: String
        let name: String

        public init(clientID: String, name: String) {
            self.clientID = clientID
            self.name = name
        }
    }

    private let registration: Registration?
    private let session: URLSession
    private let store: any SecretStore
    private let wait: @Sendable (Duration) async throws -> Void

    private var pending: DeviceCodeResponse?
    private var saved: Credentials?
    private var hasRead = false
    private var renewal: Task<Credentials?, Never>?

    /// - Parameter registration: Without one, only a token can be used.
    public init(_ registration: Registration? = nil) {
        self.init(registration, session: .withoutTraces, store: Keychain(service: "app.revbud.github"))
    }

    init(
        _ registration: Registration?,
        session: URLSession,
        store: any SecretStore,
        wait: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.registration = registration
        self.session = session
        self.store = store
        self.wait = wait
    }

    public func current() -> Connection? { credentials().map(connection) }

    public func signOut() {
        renewal?.cancel()
        renewal = nil
        pending = nil
        keep(nil)
    }

    private func connection(_ credentials: Credentials) -> Connection {
        let page = if let registration, !credentials.isPersonal {
            "https://github.com/apps/\(registration.name)/installations/new"
        } else {
            "https://github.com/settings/personal-access-tokens"
        }
        return Connection(name: credentials.login, accessPage: URL(string: page)!)
    }
}

// MARK: - Signing in with a token

extension GitHubAccount {
    /// Workflow runs and commit statuses stand in for checks, which no token of this kind may read.
    public nonisolated func tokenPage(for owner: String?, canPost: Bool) -> URL {
        let choices = [
            ("name", canPost ? "revbud, posting" : "revbud"),
            ("description", canPost ? "Reads pull requests, and posts reviews when asked to." : "Reads pull requests, and nothing else."),
            ("contents", "read"), ("pull_requests", canPost ? "write" : "read"), ("actions", "read"), ("statuses", "read"),
        ] + (owner.map { [("target_name", $0)] } ?? [])

        return URL(string: "https://github.com/settings/personal-access-tokens/new")!
            .appending(queryItems: choices.map(URLQueryItem.init))
    }

    public func use(token: String) async throws(SignInProblem) -> Connection {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard token.wholeMatch(of: /[A-Za-z0-9_]+/) != nil else { throw .tokenRefused }

        return try await welcome { Credentials(login: $0, token: token, expiry: nil, refreshToken: nil, isPersonal: true) }
    }
}

// MARK: - Signing in with a code

extension GitHubAccount {
    public nonisolated var offersCode: Bool { registration != nil }

    public func begin() async throws(SignInProblem) -> SignInCode {
        let code = try await post("login/device/code", ["client_id": clientID()], as: DeviceCodeResponse.self)

        // The person is about to type a code there, so it has to be GitHub.
        guard code.verificationUri.scheme == "https", code.verificationUri.host() == "github.com" else {
            throw .unexpected("GitHub sent an address that isn’t on github.com.")
        }
        pending = code
        return SignInCode(code.userCode, page: code.verificationUri)
    }

    public func finish() async throws(SignInProblem) -> Connection {
        guard let code = pending else { throw .codeExpired }
        defer { pending = nil }

        var interval = code.interval
        let expiry = Date(timeIntervalSinceNow: TimeInterval(code.expiresIn))

        while Date.now < expiry {
            do { try await wait(.seconds(interval)) } catch { throw .refused }

            let answer: TokenResponse
            do throws(SignInProblem) {
                answer = try await post("login/oauth/access_token", [
                    "client_id": clientID(),
                    "device_code": code.deviceCode,
                    "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
                ], as: TokenResponse.self)
            } catch .offline {
                continue
            }

            switch answer.error {
            case nil:
                guard answer.accessToken != nil else { throw .unexpected("GitHub sent no sign-in.") }
                return try await welcome { Credentials(answer, login: $0)! }
            case "authorization_pending": continue
            case "slow_down": interval = max(answer.interval ?? 0, interval + 5)
            case "access_denied": throw .refused
            case "expired_token": throw .codeExpired
            case let error?: throw .unexpected("GitHub refused the sign-in (\(error)).")
            }
        }
        throw .codeExpired
    }

    private func clientID() throws(SignInProblem) -> String {
        guard let registration else { throw .unexpected("This build of revbud can’t sign in with a code.") }
        return registration.clientID
    }

    /// Asks GitHub whose sign-in this is, which also proves that it works.
    private func welcome(_ credentials: (_ login: String) -> Credentials) async throws(SignInProblem) -> Connection {
        var request = URLRequest(url: URL(string: "https://api.github.com/user")!)
        request.setValue("Bearer \(credentials("").token)", forHTTPHeaderField: "Authorization")
        let user = try await send(request, as: PullRequestResponse.User.self)

        guard !Task.isCancelled else { throw .refused }
        let signedIn = credentials(user.login)
        guard keep(signedIn) else { throw .unexpected("The sign-in could not be saved in the Keychain.") }
        return connection(signedIn)
    }
}

// MARK: - Staying signed in

extension GitHubAccount {
    /// A token that works now, or `nil` when nobody is signed in.
    func token() async -> String? {
        guard let current = credentials() else { return nil }
        guard current.needsRenewal else { return current.token }

        // GitHub accepts a renewal once, so everyone who asks meanwhile waits for the same one.
        let task = renewal ?? Task { await renew(current) }
        renewal = task
        let renewed = await task.value
        renewal = nil
        return renewed?.token
    }

    /// Signs out if GitHub refused the token that is still in use.
    func reject(_ token: String) {
        if saved?.token == token { keep(nil) }
    }

    private func renew(_ old: Credentials) async -> Credentials? {
        guard let refreshToken = old.refreshToken, let clientID = registration?.clientID else {
            keep(nil)
            return nil
        }

        let answer = try? await post("login/oauth/access_token", [
            "client_id": clientID, "grant_type": "refresh_token", "refresh_token": refreshToken,
        ], as: TokenResponse.self)

        guard !Task.isCancelled else { return nil }
        // Without an answer the old sign-in may still be good, so it stays for the next try.
        guard let answer else { return old }

        let renewed = Credentials(answer, login: old.login)
        keep(renewed)
        return renewed
    }

    private func credentials() -> Credentials? {
        if !hasRead {
            saved = store.read().flatMap { try? JSONDecoder().decode(Credentials.self, from: $0) }
            hasRead = true
        }
        return saved
    }

    @discardableResult
    private func keep(_ credentials: Credentials?) -> Bool {
        saved = credentials
        hasRead = true
        guard let credentials, let data = try? JSONEncoder().encode(credentials) else {
            store.delete()
            // What only this account could see goes with it.
            session.configuration.urlCache?.removeAllCachedResponses()
            return credentials == nil
        }
        return store.write(data)
    }
}

// MARK: - Requests

extension GitHubAccount {
    private func post<Response: Decodable>(
        _ path: String,
        _ body: [String: String],
        as _: Response.Type
    ) async throws(SignInProblem) -> Response {
        var request = URLRequest(url: URL(string: "https://github.com")!.appending(path: path))
        request.httpMethod = "POST"
        request.httpBody = try? JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await send(request, as: Response.self)
    }

    private func send<Response: Decodable>(
        _ request: URLRequest,
        as _: Response.Type
    ) async throws(SignInProblem) -> Response {
        var request = request
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            switch (response as? HTTPURLResponse)?.statusCode {
            case 200: break
            case 401: throw SignInProblem.tokenRefused
            default: throw SignInProblem.unexpected("GitHub didn’t accept the sign-in. Try again later.")
            }
            return try GitHubAPI.decoder.decode(Response.self, from: data)
        } catch let problem as SignInProblem {
            throw problem
        } catch let error as URLError where error.isAboutConnection {
            throw .offline
        } catch {
            throw .unexpected("GitHub sent an answer that could not be read.")
        }
    }
}

struct Credentials: Codable, Sendable {
    let login: String
    let token: String
    let expiry: Date?
    let refreshToken: String?
    /// Made by the person, and not by revbud's own sign-in.
    let isPersonal: Bool

    var needsRenewal: Bool { expiry.map { $0 < Date(timeIntervalSinceNow: 5 * 60) } ?? false }

    init(login: String, token: String, expiry: Date?, refreshToken: String?, isPersonal: Bool = false) {
        self.login = login
        self.token = token
        self.expiry = expiry
        self.refreshToken = refreshToken
        self.isPersonal = isPersonal
    }

    init?(_ answer: TokenResponse, login: String) {
        guard let token = answer.accessToken else { return nil }
        self.init(
            login: login,
            token: token,
            expiry: answer.expiresIn.map { Date(timeIntervalSinceNow: TimeInterval($0)) },
            refreshToken: answer.refreshToken
        )
    }
}

extension URLSession {
    /// Private code must not end up in a cache on disk. In memory GitHub's last answers are kept,
    /// so that it can say they still hold instead of sending them again.
    static let withoutTraces: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        // The system keeps no single answer larger than a twentieth of this.
        configuration.urlCache = URLCache(memoryCapacity: 32 << 20, diskCapacity: 0)
        return URLSession(configuration: configuration)
    }()
}
