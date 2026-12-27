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

    /// What changed on the way from one commit to another.
    ///
    /// Without an account it comes from the website instead of the API, where it does not count
    /// against the few requests an hour the API allows. The website never gets the token.
    func diff(
        of repository: String,
        from base: String,
        to head: String
    ) async throws(PullRequestProblem) -> String {
        if let token = await account?.token() {
            var request = request(for: "repos/\(repository)/compare/\(base)...\(head)", query: [:])
            request.setValue("application/vnd.github.diff", forHTTPHeaderField: "Accept")
            return String(decoding: try await send(request, token: token), as: UTF8.self)
        }

        let url = URL(string: "https://github.com")!.appending(path: "\(repository)/compare/\(base)...\(head).diff")
        return String(decoding: try await send(URLRequest(url: url), token: nil), as: UTF8.self)
    }

    private func request(for path: String, query: [String: String]) -> URLRequest {
        let url = URL(string: "https://api.github.com")!
            .appending(path: path)
            .appending(queryItems: query.sorted { $0.key < $1.key }.map(URLQueryItem.init))

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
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

        if response.statusCode == 401, let token {
            await account?.reject(token)
            throw .signInExpired
        }
        if let problem = problem(in: response) { throw problem }
        return data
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
