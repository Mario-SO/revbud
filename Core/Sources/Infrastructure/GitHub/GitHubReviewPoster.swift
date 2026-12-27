import Foundation
import PullRequests
import Reviews

/// Posts a review with one request, so that it is there as a whole or not at all.
public struct GitHubReviewPoster: ReviewPoster {
    private let session: URLSession
    private let account: GitHubAccount

    public init(account: GitHubAccount) {
        self.init(session: .withoutTraces, account: account)
    }

    init(session: URLSession, account: GitHubAccount) {
        self.session = session
        self.account = account
    }

    public func post(_ review: ReviewToPost) async throws(PostingProblem) -> PostedReview {
        guard let token = await account.token() else { throw .notSignedIn }

        let path = "repos/\(review.link.repositoryName)/pulls/\(review.link.number)/reviews"
        var request = GitHubAPI(session: session, account: account).request(for: path, query: [:])
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try? Self.encoder.encode(Body(review))

        let data: Data, status: Int
        do {
            let answer = try await session.data(for: request)
            guard let head = answer.1 as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            (data, status) = (answer.0, head.statusCode)
        } catch let error as URLError where [.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost].contains(error.code) {
            throw .offline
        } catch {
            // It may have arrived. Trying again by itself could post it twice.
            throw .unanswered
        }

        switch status {
        case 200..<300:
            let posted = try? GitHubAPI.decoder.decode(Posted.self, from: data)
            return PostedReview(id: posted?.id, page: posted?.htmlUrl ?? review.link.url)
        case 401:
            await account.reject(token)
            throw .notSignedIn
        case 403, 404: throw .mayNotWrite
        case 500...: throw .unanswered
        default: throw .refused(Refusal.reason(in: data) ?? "GitHub answered with status \(status).")
        }
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }()
}

private struct Body: Encodable {
    struct Note: Encodable {
        let path: String
        let body: String
        let line: Int
        let side: String
        let startLine: Int?
        let startSide: String?

        init(_ note: ReviewToPost.Note) {
            path = note.path
            body = note.text
            (line, side) = note.end.onGitHub
            let start = note.start == note.end ? nil : note.start.onGitHub
            startLine = start?.line
            startSide = start?.side
        }
    }

    let commitId: String
    let event: String
    let body: String
    let comments: [Note]

    init(_ review: ReviewToPost) {
        commitId = review.revision.sha
        body = review.text
        comments = review.notes.map(Note.init)
        event = switch review.verdict {
        case .comment: "COMMENT"
        case .approve: "APPROVE"
        case .requestChanges: "REQUEST_CHANGES"
        }
    }
}

private extension LinePosition {
    var onGitHub: (line: Int, side: String) {
        switch self {
        case .old(let number): (number, "LEFT")
        case .new(let number): (number, "RIGHT")
        }
    }
}

private struct Posted: Decodable {
    let id: Int?
    let htmlUrl: URL?
}

/// GitHub explains itself in `errors`, sometimes with words and sometimes with objects.
private struct Refusal: Decodable {
    enum Reason: Decodable {
        case text(String?)

        init(from decoder: any Decoder) throws {
            if let text = try? decoder.singleValueContainer().decode(String.self) {
                self = .text(text)
            } else {
                self = .text((try? Detail(from: decoder))?.message)
            }
        }
    }

    struct Detail: Decodable { let message: String? }

    let message: String?
    let errors: [Reason]?

    static func reason(in data: Data) -> String? {
        guard let refusal = try? JSONDecoder().decode(Refusal.self, from: data) else { return nil }
        let reasons = refusal.errors?.compactMap { reason -> String? in if case .text(let text?) = reason { text } else { nil } } ?? []
        return reasons.isEmpty ? refusal.message : reasons.joined(separator: " ")
    }
}
