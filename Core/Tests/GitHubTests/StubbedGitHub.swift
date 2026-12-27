import Foundation
@testable import GitHub

/// Answers requests from memory, so these tests never touch the network.
final class StubbedGitHub: URLProtocol {
    struct Response: Sendable {
        var status = 200
        var headers: [String: String] = [:]
        var body = "{}"

        static func json(_ body: String) -> Response { Response(body: body) }
    }

    nonisolated(unsafe) private static var answer: (URLRequest) -> Response = { _ in Response() }

    static func session(answering answer: @escaping (URLRequest) -> Response) -> URLSession {
        self.answer = answer
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubbedGitHub.self]
        return URLSession(configuration: configuration)
    }

    static func source(answering answer: @escaping (URLRequest) -> Response) -> GitHubPullRequestSource {
        GitHubPullRequestSource(session: session(answering: answer))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let response = Self.answer(request)
        let head = HTTPURLResponse(
            url: request.url!, statusCode: response.status, httpVersion: nil, headerFields: response.headers
        )!
        if let address = response.headers["Location"] {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: URL(string: address)!), redirectResponse: head)
        }
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(response.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

extension URLRequest {
    /// The system hands a body over as a stream.
    var sentBody: Data {
        guard let stream = httpBodyStream else { return httpBody ?? Data() }
        stream.open()
        defer { stream.close() }

        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { body.append(contentsOf: buffer[..<count]) }
        return body
    }
}
