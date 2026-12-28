import DesignSystem
import Foundation
import PullRequests
import Reading
import Reviews

/// More than the changes: the lines around them, and what was said on GitHub.
extension ReadingSession {
    func open(_ gap: Gap, in path: String, from edge: GapEdge? = nil) {
        withText(of: path) { $0.open(gap, in: path, from: edge) }
    }

    func showWhole(_ path: String, _ isWhole: Bool) {
        guard isWhole else { return reader.showWhole(path, false) }
        withText(of: path) { $0.showWhole(path, true) }
    }

    /// Gets the rest of a file that shows whole, when it comes into view.
    func fill(_ path: String) {
        if reader.isWhole(path), reader.needsText(of: path) { withText(of: path, isAsked: false) { _ in } }
    }

    /// Opens what is left out on both sides of the change the cursor is in.
    func showMore() {
        guard let cursor = reader.focusedPane.cursor, cursor.position != nil else { return }
        withText(of: cursor.path) { $0.openAroundCursor() }
    }

    /// Reads the rest of a file first, unless that was done before.
    private func withText(of path: String, isAsked: Bool = true, then show: @escaping (Reader) -> Void) {
        guard reader.needsText(of: path) else {
            if isAsked, reader.isBeyondReach(path) { say("There is no more of this file to show") }
            return show(reader)
        }
        guard arriving.insert(path).inserted else { return }
        let head = reader.pullRequest.head

        Task {
            defer { arriving.remove(path) }
            do throws(PullRequestProblem) {
                let text = try await desk.text(of: path)
                // The review may have moved on to newer commits by now.
                guard reader.pullRequest.head == head else { return }
                reader.take(text, of: path)
                if isAsked, reader.isBeyondReach(path) { say("There is no more of this file to show") }
                show(reader)
            } catch {
                if isAsked { say(error.explanation) }
            }
        }
    }
}

// MARK: - What was said on GitHub

extension ReadingSession {
    /// The comments that GitHub's copy is shown for, which revbud then leaves out. Not the one
    /// being rewritten: its words must stay where they are.
    var commentsOnGitHub: Set<Comment.ID> {
        guard let review = desk.review, let conversation = desk.conversation else { return [] }
        let shown = review.comments(shownIn: conversation, underLines: showsDiscussions)
        return shown.subtracting([markup.draft?.comment].compactMap(\.self))
    }

    /// The comments that show as revbud's own.
    var ownComments: [Comment] {
        let hidden = commentsOnGitHub
        return desk.review?.comments.filter { !hidden.contains($0.id) } ?? []
    }

    func toggleConversation() {
        if UserDefaults.standard.bool(forKey: ReadingPreference.isConversationShown) { return hideConversation() }
        wantsConversation = true
        showConversation()
    }

    func showConversation() { UserDefaults.standard.set(true, forKey: ReadingPreference.isConversationShown) }

    /// Asks first when a comment is being written in it.
    func hideConversation() {
        let hide = { UserDefaults.standard.set(false, forKey: ReadingPreference.isConversationShown) }
        if markup.draft?.subject == .pullRequest { leaveDraft(then: hide) } else { hide() }
    }

    /// Goes to the code a discussion is about, wherever the diff ends.
    func show(_ discussion: Discussion) {
        guard let position = discussion.position else { return reader.show(discussion.path) }
        if let place = place(of: discussion) { return reader.show(place) }

        guard case .new(let number) = position else { return reader.show(discussion.path) }
        withText(of: discussion.path) { reader in
            reader.open(line: number, in: discussion.path)
            reader.show(DiffCursor(path: discussion.path, position: position))
        }
    }

    func moveToDiscussion(backwards: Bool) {
        guard let conversation = desk.conversation else { return readConversation { self.moveToDiscussion(backwards: backwards) } }
        let paths = Set(reader.filesInReach.map(\.path))
        let discussions = conversation.discussions.filter { $0.isInDiff && paths.contains($0.path) }
        guard !discussions.isEmpty else { return say("No thread from GitHub is on this code") }
        reader.moveToNext(of: discussions.compactMap(place), backwards: backwards)
    }

    /// Without an account it is only read once someone asks for it.
    private func readConversation(then goOn: @escaping () -> Void) {
        Task {
            await desk.readConversation()
            if desk.conversation != nil { goOn() } else if let problem = desk.conversationProblem { say(problem.explanation) }
        }
    }

    /// The line a discussion is under. GitHub may name an unchanged line by its old number.
    private func place(of discussion: Discussion) -> DiffCursor? {
        guard let position = discussion.position else { return reader.start(of: discussion.path) }
        let lines = reader.pullRequest.file(at: discussion.path)?.hunks.lazy.flatMap(\.lines)
        let line = lines?.first { line in
            if line.id == position { return true }
            if case .old(let number) = position { return line.kind == .unchanged && line.oldNumber == number }
            return false
        }
        return line.map { DiffCursor(path: discussion.path, position: $0.id) }
    }
}

extension Discussion {
    /// Whether the code it is about is what the diff shows.
    var isInDiff: Bool { !isOutdated }
}
