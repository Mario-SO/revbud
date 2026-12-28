import Foundation
import PullRequests

/// What was said about a pull request, and its checks. GitHub keeps them in five places.
extension GitHubPullRequestSource {
    public func conversation(on pullRequest: PullRequest) async throws(PullRequestProblem) -> Conversation {
        let repository = "repos/\(pullRequest.link.repositoryName)"
        let number = pullRequest.link.number
        let silence = silences.take(pullRequest.link)

        async let comments = result { () async throws(PullRequestProblem) in
            silence.hasNoComments ? [] : try await all(MessageResponse.self, at: "\(repository)/issues/\(number)/comments")
        }
        async let reviews = result { () async throws(PullRequestProblem) in
            try await all(MessageResponse.self, at: "\(repository)/pulls/\(number)/reviews")
        }
        async let notes = result { () async throws(PullRequestProblem) in
            silence.hasNoNotes ? [] : try await all(MessageResponse.self, at: "\(repository)/pulls/\(number)/comments")
        }
        async let checks = checks(on: pullRequest.head.revision, in: repository)
        async let resolved = resolvedDiscussions(on: pullRequest.link)

        let messages = try await comments.get().map { $0.message() } + reviews.get().compactMap(\.review)
        return Conversation(
            messages: messages.sorted { $0.date < $1.date },
            discussions: discussions(of: try await notes.get(), at: pullRequest.head.revision, resolved: await resolved),
            checks: await checks,
            reader: await api.account?.current()?.name
        )
    }

    private func all<Item: Decodable>(_: Item.Type, at path: String) async throws(PullRequestProblem) -> [Item] {
        var items: [Item] = []
        // Longer conversations than this are not read next to a diff.
        for page in 1...5 {
            let next = try await api.get([Item].self, at: path, query: ["per_page": "100", "page": "\(page)"])
            items += next
            if next.count < 100 { break }
        }
        return items
    }

    /// A reply names the message it all started with. Discussions keep the order of the first ones.
    private func discussions(of notes: [MessageResponse], at head: Revision, resolved: Set<Int>) -> [Discussion] {
        let replies = Dictionary(grouping: notes.filter { $0.inReplyToId != nil }) { $0.inReplyToId ?? 0 }

        return notes.filter { $0.inReplyToId == nil }.compactMap { first in
            let isAboutFile = first.subjectType == "file"
            return Discussion(
                path: first.path ?? "",
                position: first.line.map(first.position),
                firstPosition: first.originalLine.map(first.position),
                isOutdated: isAboutFile ? false : first.line == nil || first.commitId != head.sha,
                isResolved: resolved.contains(first.id),
                messages: ([first] + (replies[first.id] ?? [])).map { $0.message() }
            )
        }
    }

    /// The list of messages doesn't say which discussions are over. Only this does, and it takes
    /// an account.
    private func resolvedDiscussions(on link: PullRequestLink) async -> Set<Int> {
        guard await api.isSignedIn else { return [] }
        let answer = try? await api.ask(DiscussionsResponse.self, """
            query($owner: String!, $name: String!, $number: Int!) {
              repository(owner: $owner, name: $name) { pullRequest(number: $number) {
                reviewThreads(last: 100) { nodes { isResolved comments(first: 1) { nodes { databaseId } } } }
              } }
            }
            """, about: ["owner": link.owner, "name": link.repository, "number": link.number])
        let threads = answer?.repository?.pullRequest?.reviewThreads.nodes ?? []
        return Set(threads.filter(\.isResolved).flatMap { $0.comments.nodes.map(\.databaseId) })
    }

    // MARK: Checks

    private func checks(on revision: Revision, in repository: String) async -> [Check]? {
        let commit = "\(repository)/commits/\(revision.sha)"
        async let statuses = result { () async throws(PullRequestProblem) in
            try await api.get(StatusesResponse.self, at: "\(commit)/status", query: ["per_page": "100"]).statuses.map(\.check)
        }
        async let runs = checkRuns(at: commit, or: "\(repository)/actions/runs", revision: revision)

        let found = await [runs, statuses].compactMap { try? $0.get() }
        guard !found.isEmpty else { return nil }

        return found.flatMap(\.self).sorted {
            ($0.state.rawValue, $0.name.lowercased()) < ($1.state.rawValue, $1.name.lowercased())
        }
    }

    /// A token someone made themselves may not read checks. It may read the workflows, which are
    /// what most checks come from.
    private func checkRuns(
        at commit: String, or workflows: String, revision: Revision
    ) async -> Result<[Check], PullRequestProblem> {
        let runs = await result { () async throws(PullRequestProblem) in
            try await api.get(CheckRunsResponse.self, at: "\(commit)/check-runs", query: ["per_page": "100"]).checkRuns
        }
        if case .failure(let problem) = runs, problem == .forbidden || problem == .notFound {
            return await result { () async throws(PullRequestProblem) in
                try await api.get(WorkflowRunsResponse.self, at: workflows, query: ["head_sha": revision.sha, "per_page": "100"])
                    .workflowRuns.map(\.check)
            }
        }
        return runs.map { $0.map(\.check) }
    }

    private func result<Success: Sendable>(
        _ work: () async throws(PullRequestProblem) -> Success
    ) async -> Result<Success, PullRequestProblem> {
        do throws(PullRequestProblem) { return .success(try await work()) } catch { return .failure(error) }
    }
}

// MARK: - Responses

/// A comment, a review or a note on the code: they have nearly the same fields.
struct MessageResponse: Decodable, Sendable {
    let id: Int
    let user: PullRequestResponse.User?
    let body: String?
    let createdAt: Date?
    let submittedAt: Date?
    let htmlUrl: URL?
    let state: String?

    let path: String?
    let line: Int?
    let originalLine: Int?
    let side: String?
    let subjectType: String?
    let commitId: String?
    let inReplyToId: Int?
    let pullRequestReviewId: Int?

    func position(_ line: Int) -> LinePosition { side == "LEFT" ? .old(line) : .new(line) }

    func message(verdict: Verdict? = nil) -> Message {
        Message(
            id: "\(verdict == nil ? "comment" : "review") \(id)",
            author: user?.name ?? "ghost",
            isBot: user?.isBot ?? false,
            text: body ?? "",
            date: createdAt ?? submittedAt ?? .distantPast,
            url: htmlUrl,
            verdict: verdict,
            review: verdict == nil ? pullRequestReviewId : id
        )
    }

    /// Nil for a review that says nothing by itself, such as one that only holds notes.
    var review: Message? {
        let verdict: Verdict? = switch state {
        case "APPROVED": .approve
        case "CHANGES_REQUESTED": .requestChanges
        case "COMMENTED", "DISMISSED": .comment
        default: nil
        }
        guard let verdict, verdict != .comment || body?.isEmpty == false else { return nil }
        return message(verdict: verdict)
    }
}

extension PullRequestResponse.User {
    var isBot: Bool { type == "Bot" }
    var name: String { login.hasSuffix("[bot]") ? String(login.dropLast(5)) : login }
}

struct CheckRunsResponse: Decodable, Sendable {
    let checkRuns: [CheckRunResponse]
}

struct WorkflowRunsResponse: Decodable, Sendable {
    let workflowRuns: [CheckRunResponse]
}

struct CheckRunResponse: Decodable, Sendable {
    struct Output: Decodable, Sendable { let title: String? }

    let name: String?
    let status: String
    let conclusion: String?
    let htmlUrl: String?
    let output: Output?

    var check: Check {
        Check(name: name ?? "Check", state: state, detail: detail, url: htmlUrl.flatMap(URL.init))
    }

    private var state: Check.State {
        guard status == "completed" else { return .running }
        return switch conclusion {
        case "success": .passed
        case "neutral", "skipped", "stale", nil: .skipped
        case "action_required": .needsAction
        default: .failed
        }
    }

    private var detail: String? {
        if let title = output?.title, !title.isEmpty { return title }
        return switch conclusion {
        case "cancelled": "Cancelled"
        case "timed_out": "Took too long"
        case "startup_failure": "Could not start"
        case "action_required": "Someone has to approve it first"
        default: status == "queued" ? "Queued" : nil
        }
    }
}

struct StatusesResponse: Decodable, Sendable {
    struct Status: Decodable, Sendable {
        let context: String
        let state: String
        let description: String?
        let targetUrl: String?

        var check: Check {
            let state: Check.State = switch state {
            case "success": .passed
            case "pending": .running
            default: .failed
            }
            return Check(name: context, state: state, detail: description, url: targetUrl.flatMap(URL.init))
        }
    }

    let statuses: [Status]
}

private struct DiscussionsResponse: Decodable, Sendable {
    struct Repository: Decodable, Sendable { let pullRequest: PullRequest? }
    struct PullRequest: Decodable, Sendable { let reviewThreads: List<Discussion> }
    struct Discussion: Decodable, Sendable {
        let isResolved: Bool
        let comments: List<Note>
    }
    struct Note: Decodable, Sendable { let databaseId: Int }

    let repository: Repository?
}

/// What GitHub answers with when it is asked a question about many things.
struct List<Node: Decodable & Sendable>: Decodable, Sendable {
    let nodes: [Node]
}
