import Foundation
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
    public private(set) var recentReviews: [RecentReview] = []
    /// What was said about it on GitHub, once it has been read.
    public private(set) var conversation: Conversation?
    public private(set) var conversationProblem: PullRequestProblem?
    /// Comments taken out of the open review, the latest last, while they can be put back.
    public private(set) var removedComments: [Comment] = []

    /// What went wrong the last time each review was posted, until it has been read.
    private var postingProblems: [Review.ID: PostingProblem] = [:]
    /// The reviews on their way to GitHub.
    private var posting: [Review.ID: Task<Result<URL, PostingProblem>, Never>] = [:]

    /// Set when the last change could not be written to disk.
    public private(set) var hasUnsavedChanges = false

    private let source: any PullRequestSource
    private let library: any ReviewLibrary
    private let poster: (any ReviewPoster)?
    private var loading: Task<Void, Never>?
    private var lastSave: Task<Void, Never>?
    private var unsaved: [Review.ID: Review] = [:]
    /// The latest version with all lines of the files that were looked at closer.
    private var wholeFiles: PullRequest?

    /// - Parameter poster: Without one, reviews can't be posted from this app.
    public init(source: any PullRequestSource, library: any ReviewLibrary, poster: (any ReviewPoster)? = nil) {
        self.source = source
        self.library = library
        self.poster = poster
    }
}

// MARK: - Opening

extension ReviewDesk {
    /// Puts the review from last time back on the desk.
    public func resume() async {
        await readLibrary()
        guard review == nil, activity == .idle, let latest = recentReviews.first else { return }
        let saved = await saved(latest.id)
        // The person may have opened something else in the meantime.
        if review == nil, activity == .idle, let saved { show(saved) }
    }

    /// Opens a pull request, carrying on with the saved review if there is one.
    public func open(_ link: PullRequestLink) async {
        // Before the library has answered, a saved review would look like a new one, and its
        // comments would be written over.
        activity = .opening(link)
        await readLibrary()
        guard activity == .opening(link) else { return }

        if recentReviews.contains(where: { $0.id == link }) {
            let saved = await saved(link)
            guard activity == .opening(link) else { return }
            activity = .idle
            guard let saved else {
                problem = Problem(link: link, reason: .unexpected("Couldn’t read the saved review. Your notes haven’t been changed."))
                return
            }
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
        forgetConversation()
    }

    /// Reads the library once, whoever asks first. After that the desk knows what is in it.
    public func readLibrary() async {
        let loading = loading ?? Task { recentReviews = await library.reviews() }
        self.loading = loading
        await loading.value
    }

    /// A review from the library, with every change made here so far.
    private func saved(_ id: Review.ID) async -> Review? {
        var saved: Review?
        var save: Task<Void, Never>?
        repeat {
            if let review, review.id == id { return review }
            save = lastSave
            await save?.value
            saved = await library.review(id)
        } while save != lastSave // It may have been opened and changed while it was read.
        return unsaved[id] ?? saved
    }

    private func show(_ review: Review) {
        self.review = review
        secondPass = nil
        problem = nil
        removedComments = []
        forgetConversation()
        change { $0.reopen() }
    }
}

// MARK: - Commenting

extension ReviewDesk {
    public func comment(on subject: Comment.Subject, saying text: String) {
        change { $0.comment(on: subject, saying: text) }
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
        guard let link = review?.id, activity == .idle else { return }
        guard let latest = await fetch(link, as: .lookingAgain(link)), let review, review.id == link else { return }

        secondPass = nil
        wholeFiles = nil
        guard let pass = SecondPass(over: review, at: latest) else {
            return change { $0.refresh(from: latest) }
        }

        // Moving on before these files arrive would discard comments outside the diff.
        let paths = pass.pathsToRead(for: review)
        guard !paths.isEmpty else { return secondPass = pass }
        activity = .lookingAgain(link)
        var files = latest.files
        for path in paths {
            let text = try? await source.text(of: path, in: latest)
            guard activity == .lookingAgain(link), self.review?.openedAt == review.openedAt else { return }
            guard let text, let index = files.firstIndex(where: { $0.path == path }),
                  let leftOut = files[index].linesLeftOut(of: text) else { continue }
            files[index] = files[index].showingEverything(leftOut)
        }
        activity = .idle
        wholeFiles = latest.showing(files)
        secondPass = checkedPass(at: latest)
    }

    private func checkedPass(at latest: PullRequest) -> SecondPass? {
        guard let review, let pass = SecondPass(over: review, at: latest, reading: wholeFiles) else { return nil }
        guard pass.pathsToRead(for: review).isEmpty else {
            problem = Problem(link: review.id, reason: .unexpected("Couldn’t check every commented line. Check for new commits again before moving on."))
            return nil
        }
        return pass
    }

    /// Continues the review on the new revision.
    public func moveOn() {
        defer {
            secondPass = nil
            wholeFiles = nil
        }
        // Check comments written since the first look as well.
        guard let secondPass, let latest = checkedPass(at: secondPass.pullRequest) else { return }
        change { $0.moveOn(from: latest) }
        // Their code may be gone.
        removedComments = []
    }
}

// MARK: - Beyond the diff

extension ReviewDesk {
    /// A whole file as it is in this review, or `nil` when it isn't text.
    public func text(of path: String) async throws(PullRequestProblem) -> String? {
        guard let review else { return nil }
        return try await source.text(of: path, in: review.pullRequest)
    }

    /// Reads what was said on GitHub, again if it was read before.
    public func readConversation() async {
        guard let pullRequest = review?.pullRequest else { return }
        let result: Result<Conversation, PullRequestProblem>
        do throws(PullRequestProblem) {
            result = .success(try await source.conversation(on: pullRequest))
        } catch {
            result = .failure(error)
        }
        guard review?.id == pullRequest.link else { return }

        switch result {
        case .success(let conversation):
            // Together, so that a comment never shows twice or not at all in between.
            if var known = review {
                known.recognize(in: conversation)
                if known != review { change { $0 = known } }
            }
            self.conversation = conversation
            conversationProblem = nil
        case .failure(let problem):
            conversationProblem = problem
        }
    }

    private func forgetConversation() {
        conversation = nil
        conversationProblem = nil
    }
}

// MARK: - Posting

extension ReviewDesk {
    public var canPost: Bool { poster != nil }

    /// Whether the open review is on its way to GitHub.
    public var isPosting: Bool { review.map { posting[$0.id] != nil } ?? false }

    public var postingProblem: PostingProblem? { review.flatMap { postingProblems[$0.id] } }

    /// Posts the review to GitHub, where everyone who can see the pull request reads it. Only
    /// ever call it when the person has just said so. Returns where it can be read.
    ///
    /// Asked again while the review is on its way, it waits for that one and posts nothing.
    public func post(_ review: ReviewToPost) async throws(PostingProblem) -> URL {
        guard let poster else { throw .notSignedIn }
        if let underway = posting[review.link] { return try await underway.value.get() }

        postingProblems[review.link] = nil
        let sending = Task { () -> Result<URL, PostingProblem> in
            defer { posting[review.link] = nil }
            do throws(PostingProblem) {
                let posted = try await poster.post(review)
                await keep(posted, of: review)
                return .success(posted.page)
            } catch {
                postingProblems[review.link] = error
                return .failure(error)
            }
        }
        posting[review.link] = sending
        return try await sending.value.get()
    }

    /// Forgets what went wrong, once it has been read. A review that may be on GitHub stays in
    /// doubt until it is posted again.
    public func dismissPostingProblem() {
        guard let review, postingProblems[review.id] != .unanswered else { return }
        postingProblems[review.id] = nil
    }

    /// The person may have gone on to another review while GitHub was answering.
    private func keep(_ posted: PostedReview, of review: ReviewToPost) async {
        guard var saved = await saved(review.link) else { return }
        if self.review?.id == review.link {
            // Undo can bring back a comment edited and then removed while posting.
            let sent = review.comments.filter { sent in
                !removedComments.contains { $0.id == sent.id && $0.text != sent.text }
            }
            return change { $0.markAsPosted(sent, with: posted.id) }
        }
        saved.markAsPosted(review.comments, with: posted.id)
        save(saved)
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
            let earlier = secondPass?.pullRequest ?? review?.pullRequest
            result = .success(try await source.pullRequest(at: link, knowing: earlier))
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
        recentReviews.insert(RecentReview(review), at: 0)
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
                // Only the desk has it now, until a later change is saved.
                if unsaved[review.id] == nil { unsaved[review.id] = review }
                hasUnsavedChanges = true
            }
        }
    }

    /// Waits until every change so far has been written, and first for what is on its way to
    /// GitHub: forgetting that it was posted would post it twice.
    public func finishSaving() async {
        for sending in posting.values { _ = await sending.value }
        await lastSave?.value
    }
}
