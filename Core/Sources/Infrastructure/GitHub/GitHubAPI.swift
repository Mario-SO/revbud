import Foundation
import PullRequests

/// Sends one request and turns every way it can fail into a `PullRequestProblem`.
struct GitHubAPI: Sendable {
    let session: URLSession
    /// Without one, only public repositories can be read.
    let account: GitHubAccount?

    func get<Response: Decodable>(
        _: Response.Type,
        at path: String,
        query: [String: String] = [:]
    ) async throws(PullRequestProblem) -> Response {
        let data = try await send(request(for: path, query: query), token: await account?.token())

        do {
            return try Self.decoder.decode(Response.self, from: data)
        } catch {
            throw .unexpected("GitHub sent an answer that could not be read.")
        }
    }

    /// Where code can be read.
    enum Place { case website, api }

    /// The website sends code compressed, and does not count it against the few requests an hour
    /// the API allows. It never gets the token, so it is asked only for what everyone may see.
    /// Without an account there is nothing else to ask for.
    func places(isPublic: Bool) async -> [Place] {
        guard await isSignedIn else { return [.website] }
        return isPublic ? [.website, .api] : [.api]
    }

    /// What changed on the way from one commit to another.
    func diff(
        of repository: String,
        from base: String,
        to head: String,
        in place: Place
    ) async throws(PullRequestProblem) -> String {
        var request: URLRequest
        switch place {
        case .website:
            request = URLRequest(url: URL(string: "https://github.com")!.appending(path: "\(repository)/compare/\(base)...\(head).diff"))
        case .api:
            request = self.request(for: "repos/\(repository)/compare/\(base)...\(head)", query: [:])
            request.setValue("application/vnd.github.diff", forHTTPHeaderField: "Accept")
        }
        // The review keeps what it says, so nobody asks for it twice.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let data = try await send(request, token: place == .api ? await account?.token() : nil)
        forget(request)
        return String(decoding: data, as: UTF8.self)
    }

    /// A whole file at one commit, which is the same however often it is read.
    func file(
        at path: String, of repository: String, revision: String, in place: Place
    ) async throws(PullRequestProblem) -> Data {
        var request: URLRequest
        switch place {
        case .website:
            request = URLRequest(url: URL(string: "https://raw.githubusercontent.com")!.appending(path: "\(repository)/\(revision)/\(path)"))
        case .api:
            request = self.request(for: "repos/\(repository)/contents/\(path)", query: ["ref": revision])
            request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        }
        request.cachePolicy = .returnCacheDataElseLoad
        return try await send(request, token: place == .api ? await account?.token() : nil)
    }

    var isSignedIn: Bool { get async { await account?.token() != nil } }

    /// Asks for several things at once, which only works with an account. What it isn't allowed to
    /// see comes back as nothing, or as a problem when `isAllNeeded`.
    func ask<Answer: Decodable>(
        _: Answer.Type, _ question: String, about values: [String: any Encodable & Sendable] = [:], isAllNeeded: Bool = false
    ) async throws(PullRequestProblem) -> Answer {
        guard let token = await account?.token() else { throw .signInExpired }
        var request = request(for: "graphql", query: [:])
        request.httpMethod = "POST"
        request.httpBody = try? JSONEncoder().encode(Question(query: question, variables: values.mapValues(AnyEncodable.init)))

        let data = try await send(request, token: token)
        guard let answer = try? Self.decoder.decode(Envelope<Answer>.self, from: data), !isAllNeeded || answer.errors == nil else {
            throw .unexpected("GitHub sent an answer that could not be read.")
        }
        return answer.data
    }

    private struct Question: Encodable {
        let query: String
        let variables: [String: AnyEncodable]
    }

    private struct AnyEncodable: Encodable {
        let value: any Encodable
        init(_ value: any Encodable) { self.value = value }
        func encode(to encoder: any Encoder) throws { try value.encode(to: encoder) }
    }

    private struct Envelope<Answer: Decodable>: Decodable {
        struct Refusal: Decodable {}

        let data: Answer
        let errors: [Refusal]?
    }

    func request(for path: String, query: [String: String]) -> URLRequest {
        let url = URL(string: "https://api.github.com")!
            .appending(path: path)
            .appending(queryItems: query.sorted { $0.key < $1.key }.map(URLQueryItem.init))

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
        // GitHub lets answers be used again for a minute. Whoever looks for new commits wants to
        // know about now, so it is always asked whether they still hold.
        request.cachePolicy = .reloadRevalidatingCacheData
        return request
    }

    private func send(_ request: URLRequest, token: String?) async throws(PullRequestProblem) -> Data {
        var request = request
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }

        let data: Data, response: HTTPURLResponse
        do {
            let answer = try await session.data(for: request, delegate: token.map(StaysSignedIn.init))
            guard let head = answer.1 as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            (data, response) = (answer.0, head)
        } catch let error as URLError where error.isAboutConnection {
            throw .offline
        } catch {
            throw .unexpected(error.localizedDescription)
        }

        if response.statusCode != 200 { forget(request) }
        if response.statusCode == 401, let token {
            await account?.reject(token)
            throw .signInExpired
        }
        if let problem = problem(in: response) { throw problem }
        return data
    }

    private func forget(_ request: URLRequest) {
        session.configuration.urlCache?.removeCachedResponse(for: request)
    }

    private func problem(in response: HTTPURLResponse) -> PullRequestProblem? {
        let isOutOfRequests = response.value(forHTTPHeaderField: "x-ratelimit-remaining") == "0"
            || response.value(forHTTPHeaderField: "retry-after") != nil

        return switch response.statusCode {
        case 200..<300: nil
        case 403 where isOutOfRequests, 429: .rateLimited(until: response.retryDate)
        case 403: .forbidden
        case 404: .notFound
        default: .unexpected("GitHub answered with status \(response.statusCode).")
        }
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

/// Follows a repository to its new name. The system leaves the token behind on every redirect,
/// and without it GitHub says a private repository doesn't exist. Nobody but the API gets it.
private final class StaysSignedIn: NSObject, URLSessionTaskDelegate {
    private let token: String

    init(token: String) { self.token = token }

    func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest: URLRequest
    ) async -> URLRequest? {
        guard newRequest.url?.scheme == "https", newRequest.url?.host() == "api.github.com" else { return newRequest }
        var request = newRequest
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }
}

private extension HTTPURLResponse {
    var retryDate: Date? {
        if let seconds = value(forHTTPHeaderField: "retry-after").flatMap(TimeInterval.init) {
            return Date(timeIntervalSinceNow: seconds)
        }
        return value(forHTTPHeaderField: "x-ratelimit-reset")
            .flatMap(TimeInterval.init)
            .map(Date.init(timeIntervalSince1970:))
    }
}

extension URLError {
    var isAboutConnection: Bool {
        [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost]
            .contains(code)
    }
}
