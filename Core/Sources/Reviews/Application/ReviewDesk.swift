import Observation
import PullRequests

/// Everything a person can do with a review, and the state an app draws from.
///
/// Each app owns one desk and builds its own interface on top. What is selected, scrolled or
/// presented differs per platform and stays out of here.
@MainActor
@Observable
public final class ReviewDesk {
    public enum Activity: Hashable {
        case idle
        case opening(PullRequestLink)
        case lookingAgain(PullRequestLink)
    }

    public struct Problem: Hashable {
        public let link: PullRequestLink
        public let reason: PullRequestProblem
    }

    public private(set) var activity: Activity = .idle
    public private(set) var problem: Problem?
    public private(set) var review: Review?
    public private(set) var secondPass: SecondPass?
    public private(set) var recentReviews: [Review] = []
    /// Comments taken out of the open review, the latest last, while they can be put back.
    public private(set) var removedComments: [Comment] = []

    /// Set when the last change could not be written to disk.
    public private(set) var hasUnsavedChanges = false

    private let source: any PullRequestSource
    private let library: any ReviewLibrary
    private var loading: Task<Void, Never>?
    private var lastSave: Task<Void, Never>?
    private var unsaved: [Review.ID: Review] = [:]

    public init(source: any PullRequestSource, library: any ReviewLibrary) {
        self.source = source
        self.library = library
    }
}

// MARK: - Opening

extension ReviewDesk {
    /// Puts the review from last time back on the desk.
    public func resume() async {
        await load()
        if review == nil, activity == .idle, let latest = recentReviews.first { show(latest) }
    }

    /// Opens a pull request, carrying on with the saved review if there is one.
    public func open(_ link: PullRequestLink) async {
        // Before the library has answered, a saved review would look like a new one, and its
        // comments would be written over.
        activity = .opening(link)
        await load()
        guard activity == .opening(link) else { return }

        if let saved = recentReviews.first(where: { $0.id == link }) {
            show(saved)
            return await lookAgain()
        }

        guard let pullRequest = await fetch(link, as: .opening(link)) else { return }
        show(Review(of: pullRequest))
    }

    /// Clears the desk. The review stays in the library.
    public func close() {
        review = nil
        secondPass = nil
        problem = nil
        activity = .idle
        removedComments = []
    }

    /// Reads the library once, whoever asks first. After that the desk knows what is in it.
    private func load() async {
        let loading = loading ?? Task { recentReviews = await library.reviews() }
        self.loading = loading
        await loading.value
    }

    private func show(_ review: Review) {
        self.review = review
        secondPass = nil
        problem = nil
        removedComments = []
        change { $0.reopen() }
    }
}

// MARK: - Commenting

extension ReviewDesk {
    public func comment(on passage: Passage, saying text: String) {
        change { $0.comment(on: passage, saying: text) }
    }

    public func rewrite(_ id: Comment.ID, as text: String) {
        change { $0.rewrite(id, as: text) }
    }

    public func remove(_ id: Comment.ID) {
        guard let comment = review?.comments.first(where: { $0.id == id }) else { return }
        change { $0.remove(id) }
        removedComments.append(comment)
    }

    /// Undoes the last removal.
    public func putBackComment() {
        guard let comment = removedComments.popLast() else { return }
        change { $0.putBack(comment) }
    }

    /// Takes down what went wrong, once it has been read.
    public func dismissProblem() { problem = nil }
}

// MARK: - Keeping track

extension ReviewDesk {
    public func mark(_ paths: Set<String>, asViewed isViewed: Bool) {
        change { $0.mark(paths, asViewed: isViewed) }
    }
}

// MARK: - Second pass

extension ReviewDesk {
    /// Checks whether the author pushed since the review, and what that did to each comment.
    public func lookAgain() async {
        guard let link = review?.id else { return }
        guard let latest = await fetch(link, as: .lookingAgain(link)), let review, review.id == link else { return }

        secondPass = SecondPass(over: review, at: latest)
    }

    /// Continues the review on the new revision.
    public func moveOn() {
        defer { secondPass = nil }
        // Looks once more, at the comments written since the first look.
        guard let review, let secondPass, let latest = SecondPass(over: review, at: secondPass.pullRequest) else { return }
        change { $0.moveOn(from: latest) }
        // Their code may be gone.
        removedComments = []
    }
}

// MARK: - Plumbing

extension ReviewDesk {
    /// Returns `nil` when the fetch failed, or when the person moved on while it was running.
    private func fetch(_ link: PullRequestLink, as activity: Activity) async -> PullRequest? {
        self.activity = activity
        problem = nil

        let result: Result<PullRequest, PullRequestProblem>
        do throws(PullRequestProblem) {
            result = .success(try await source.pullRequest(at: link))
        } catch {
            result = .failure(error)
        }

        guard self.activity == activity else { return nil }
        self.activity = .idle

        switch result {
        case .success(let pullRequest):
            return pullRequest
        case .failure(let reason):
            problem = Problem(link: link, reason: reason)
            return nil
        }
    }

    private func change(_ edit: (inout Review) -> Void) {
        guard var review else { return }
        edit(&review)
        self.review = review

        recentReviews.removeAll { $0.id == review.id }
        recentReviews.insert(review, at: 0)
        save(review)
    }

    /// Saves one after another, so an older version never lands on top of a newer one. Changes
    /// that come while it is busy are saved together.
    private func save(_ review: Review) {
        unsaved[review.id] = review
        lastSave = Task { [library, lastSave] in
            await lastSave?.value
            guard let review = unsaved.removeValue(forKey: review.id) else { return }
            do {
                try await library.save(review)
                hasUnsavedChanges = false
            } catch {
                hasUnsavedChanges = true
            }
        }
    }

    /// Waits until every change so far has been written.
    public func finishSaving() async {
        await lastSave?.value
    }
}
