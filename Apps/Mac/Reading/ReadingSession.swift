import AppKit
import DesignSystem
import Prompts
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The review open in the window. A key, a menu item and the command palette all ask for the
/// same thing here, so they can't disagree.
@Observable
final class ReadingSession {
    /// What lies over the diff and takes the keyboard.
    enum Panel: Hashable {
        case search, files, commands, keys, posting
        case editor(EditorQuestion)
    }

    let desk: ReviewDesk
    let reader: Reader
    let markup = Markup()
    var panel: Panel?
    /// Where the comment is being written. The same lines can be open in another pane too.
    private(set) var writingPane: PaneLayout.PaneID?
    /// What the copied prompt is about, for a moment, to say that it worked.
    private(set) var copied: [Comment]?
    /// Something worth saying once, for a moment.
    var news: String?
    /// What was asked for while a comment has words nobody saved. It waits until losing them is
    /// fine.
    var interruption: (() -> Void)?
    /// Where the pointer carries something, and where the panes are. Both in the window.
    var pointer = CGPoint.zero
    @ObservationIgnored var panesFrame = CGRect.zero
    /// How much room the tabs of each pane have, and how far they are scrolled.
    @ObservationIgnored var tabWidths: [PaneLayout.PaneID: Double] = [:]
    @ObservationIgnored var tabOffsets: [PaneLayout.PaneID: Double] = [:]
    /// Where the pointer holds a tab it carries, as a share of its width.
    @ObservationIgnored var grip = 0.5
    /// Hears of every key before it does something, and may say no. The tour follows along with it.
    @ObservationIgnored var mayPerform: (ReadingCommand) -> Bool = { _ in true }
    /// The comment that was asked for, which tells apart those under the same line.
    private var askedFor: Comment.ID?
    /// The files whose rest is on its way.
    var arriving: Set<String> = []
    /// What the review says when it is posted, kept while the panel for it is closed.
    var words = ""
    var verdict = Verdict.comment
    /// What was just posted, or is on its way, for the button to say so.
    private(set) var sent: Sent?
    /// Whether what was said on GitHub shows in the diff.
    var showsDiscussions = true
    /// Whether someone asked for GitHub's conversation here. Without an account it waits for that.
    var wantsConversation = false
    /// What of GitHub's conversation was folded or unfolded by hand: it starts by how long it is.
    var toggledMessages: Set<String> = []
    /// Goes up each time search is asked for, so the field can take the keyboard again.
    private(set) var searches = 0

    init(_ review: Review, on desk: ReviewDesk, files: [ChangedFile]) {
        self.desk = desk
        reader = Reader(review.pullRequest, files: files, folded: review.viewed)
    }

    var isWriting: Bool { markup.draft != nil }
}

extension ReadingSession {
    /// Does what a key in the diff stands for. Shift may still be down after marking lines with it,
    /// and then `C` is about those lines and not about the file.
    func perform(key command: ReadingCommand) {
        guard mayPerform(command) else { return }
        let hasMarkedLines = markup.selection.map { $0.anchor != $0.head } == true
        perform(command == .commentOnFile && hasMarkedLines ? .comment : command)
    }

    func perform(_ command: ReadingCommand) {
        switch command {
        case .move(let motion):
            reader.move(motion)
            followCursor()
        case .movePages(let count): reader.movePages(count)
        case .centre: reader.centre()

        case .mark: toggleMarking()
        case .markLines(let step): markLines(step)
        case .comment: comment()
        case .commentOnFile: if let file = reader.currentFile { comment(on: file, in: reader.focusedPane) }
        case .commentOnPullRequest: commentOnPullRequest()
        case .editComment: if let comment = currentComment { edit(comment, in: reader.focusedPane) }
        case .deleteComment: if let comment = currentComment { desk.remove(comment.id) }
        case .undo: NSApp.keyWindow?.undoManager?.undo()
        case .moveToComment(let backwards): moveToComment(backwards: backwards)
        case .moveToDiscussion(let backwards): moveToDiscussion(backwards: backwards)
        case .copyLines: copyLines()
        case .copyPath: reader.currentFile?.path.copy()

        case .toggleViewed: if let file = reader.currentFile { toggleViewed(file) }
        case .toggleFold: toggleFold()
        case .foldAll: reader.foldAll(true)
        case .unfoldAll: reader.foldAll(false)
        case .toggleWhitespace: ReadingPreference.hidesWhitespace.toggle()
        case .showMore: showMore()
        case .toggleWholeFile: if let path = reader.focusedPane.path { showWhole(path, !reader.isWhole(path)) }
        case .openInEditor: openInEditor()
        case .toggleConversation: toggleConversation()
        case .toggleSplitDiff: UserDefaults.standard.set(!reader.isSplitDiff, forKey: CodeStylePreference.isSplit)

        case .search:
            panel = .search
            searches += 1
        case .moveToMatch(let backwards): reader.moveToMatch(backwards: backwards)

        case .split(let edge): reader.split(towards: edge)
        case .focus(let edge):
            reader.focus(edge)
            if reader.isInFileList { SidebarPreference.show() }
        case .focusNextPane: reader.focusNextPane()
        case .zoomPane: reader.toggleZoom()
        case .makePanesEqual: reader.makePanesEqual()
        case .movePane(let edge): reader.movePane(edge)
        case .closePane: close(reader.focusedPane)
        case .closeOtherPanes: reader.closeOtherPanes()
        case .turnTab(let count): reader.turnTab(by: count)
        case .goToTab(let number): reader.goToTab(number)
        case .closeTab: if let path = reader.focusedPane.tabs.selected { closeTabs([path], in: reader.focusedPane) }
        case .toggleWholeDiff: reader.toggleWholeDiff()

        case .showKeys: panel = .keys
        case .cancel: cancel()
        }
    }

    func perform(_ command: WindowCommand) {
        switch command {
        case .copyPrompt: copyPrompt()
        case .lookAgain: lookAgain()
        case .openOnGitHub: if let url = desk.review?.id.url { NSWorkspace.shared.open(url) }
        case .postComments: whilePostingIsOn { $0.postComments() }
        case .finishReview: whilePostingIsOn { $0.panel = .posting }
        case .openPullRequest: leaveDraft { [desk] in desk.close() }
        case .goToFile: panel = .files
        case .showCommands: panel = .commands
        case .toggleSidebar: SidebarPreference.toggle()
        case .biggerCode: CodeStylePreference.changeSize(by: 1)
        case .smallerCode: CodeStylePreference.changeSize(by: -1)
        case .standardCode: CodeStylePreference.resetSize()
        case .openSettings: break // Only a view can.
        }
    }

    private func copyPrompt() {
        guard let review = desk.review, let prompt = FixPrompt(for: review) else { return }
        prompt.text.copy()
        copied = review.comments
        forget(\.copied)
    }

    private func lookAgain() {
        Task {
            await desk.lookAgain()
            if desk.conversation != nil { await desk.readConversation() }
            guard desk.activity == .idle, desk.problem == nil, desk.secondPass == nil else { return }
            say("No new commits")
        }
    }

    /// Says something once, for a moment.
    func say(_ news: String) {
        self.news = news
        forget(\.news)
    }

    /// Takes something back after a moment, unless there is something newer to say by then.
    private func forget<News: Equatable>(_ news: ReferenceWritableKeyPath<ReadingSession, News?>, after moment: Duration = .seconds(2)) {
        let said = self[keyPath: news]
        Task {
            try? await Task.sleep(for: moment)
            if self[keyPath: news] == said { self[keyPath: news] = nil }
        }
    }

    /// Shows a comment where it is: in the diff, or beside it.
    func show(_ comment: Comment) {
        askedFor = comment.id
        if let place = place(of: comment) { reader.show(place, at: comment.passage == nil ? .top : .middle) } else { showConversation() }
    }

    /// A file that was viewed folds away, and comes back when it wasn't after all.
    func toggleViewed(_ file: ChangedFile) {
        guard let review = desk.review else { return }
        let isViewed = !review.hasViewed(file)
        mark([file.path], asViewed: isViewed)
    }

    func mark(_ paths: Set<String>, asViewed isViewed: Bool) {
        desk.mark(paths, asViewed: isViewed)
        reader.fold(paths, isViewed)
    }

    /// Returns `false` for the last pane, which stays. A comment being written there stays too: it
    /// moves on to the pane that is left.
    @discardableResult
    func close(_ pane: ReadingPane) -> Bool {
        guard reader.close(pane) else { return false }
        if writingPane == pane.id, let draft = markup.draft {
            writingPane = reader.focusedPane.id
            showDraft(draft, at: .middle)
        }
        return true
    }

    /// Asks first when a comment is being written in one of them.
    func closeTabs(_ paths: [String], in pane: ReadingPane) {
        let close = { [reader] in reader.closeTabs(paths, in: pane) }
        let isWritingThere = writingPane == pane.id && markup.draft?.subject.path.map(paths.contains) == true
        if isWritingThere { leaveDraft(then: close) } else { close() }
    }

    /// Lets go of what is carried. A comment being written goes along with its tab.
    func land() {
        let carried = reader.carried
        reader.land()
        if case .tab(let path, let source) = carried, writingPane == source, markup.draft?.subject.path == path {
            writingPane = reader.focusedPane.id
        }
    }

    private func showDraft(_ draft: Markup.Draft, at placement: ReadingPane.Jump.Placement = .anywhere) {
        guard let place = place(of: draft.subject) else { return showConversation() }
        reader.show(place, at: draft.passage == nil ? .top : placement)
    }

    /// Takes back one thing at a time, the most recent first.
    private func cancel() {
        if reader.carried != nil {
            putBack(animation: nil)
        } else if isWriting {
            leaveDraft()
        } else if markup.selection != nil {
            markup.clear()
            reader.isMarking = false
        } else if reader.matches != nil {
            reader.endSearch()
        } else if reader.isZoomed {
            reader.toggleZoom()
        }
    }

    private func toggleFold() {
        let pane = reader.focusedPane
        guard let path = pane.path, pane.content == .everything else { return }
        reader.fold([path], !reader.isFolded(path, in: pane))
    }
}

// MARK: - Leaving a comment unfinished

extension ReadingSession {
    /// Does something that ends the comment being written. Asks first if that would lose words.
    func leaveDraft(then action: @escaping () -> Void = {}) {
        let leave = { [markup] in
            markup.clear()
            action()
        }
        if markup.draft?.hasNewWords == true { interruption = leave } else { leave() }
    }

    /// Continues on the new revision. What was marked was marked on the old one, and files that
    /// changed since they were viewed open up again.
    func moveOn() {
        leaveDraft { [desk, reader] in
            let viewed = desk.review?.viewed ?? []
            desk.moveOn()
            reader.fold(viewed.subtracting(desk.review?.viewed ?? []), false)
            // It is about the lines of the older commit.
            if desk.conversation != nil { Task { await desk.readConversation() } }
        }
    }
}

// MARK: - Posting

extension ReadingSession {
    struct Sent: Equatable {
        let count: Int
        /// Where to read it, once it is there.
        var page: URL?
    }

    var isPosting: Bool { desk.isPosting || sent.map { $0.page == nil } == true }

    /// Whether something was written in the panel that nobody has posted yet.
    var hasUnfinishedWords: Bool { !words.allSatisfy(\.isWhitespace) }

    /// Opens the panel to say what only the person can: that it is good, or that it isn't.
    func finishReview(as verdict: Verdict) {
        whilePostingIsOn { session in
            session.verdict = verdict
            session.panel = .posting
        }
    }

    private func whilePostingIsOn(_ action: @escaping (ReadingSession) -> Void) {
        guard PostingPreference.isOn else { return say("Posting is off. Turn it on in Settings.") }
        guard !isPosting else { return }
        leaveDraft { [self] in action(self) }
    }

    /// Posts them as they are, so that reading goes on. Whatever needs a choice opens the panel:
    /// nothing to post, words that may belong to it, or a review that may be on GitHub already.
    private func postComments() {
        guard let review = desk.review else { return }
        let toPost = ReviewToPost(review, verdict: .comment, words: "")
        guard toPost.saysSomething, !hasUnfinishedWords, desk.postingProblem == nil else { return panel = .posting }

        post(toPost) { [self] page in
            guard page == nil, let problem = desk.postingProblem else { return }
            // Never over something being written or looked for. The button keeps saying it.
            if panel == nil, !isWriting { panel = .posting } else { say(problem.explanation) }
        }
    }

    /// Returns right away. A second click finds the first one under way.
    func post(_ review: ReviewToPost, then finish: @escaping (URL?) -> Void) {
        guard !isPosting else { return }
        sent = Sent(count: review.comments.count)

        Task {
            let page = try? await desk.post(review)
            if page == nil { sent = nil } else { sent?.page = page }
            finish(page)
            guard page != nil else { return }
            forget(\.sent, after: .seconds(4))
            if showsDiscussions || desk.conversation != nil { await desk.readConversation() }
        }
    }
}

// MARK: - Marking and commenting

extension ReadingSession {
    private func toggleMarking() {
        reader.isMarking.toggle()
        if reader.isMarking { markCursor(extending: false) } else { markup.selection = nil }
    }

    /// Goes on from what is marked where the cursor is, or starts there.
    private func markLines(_ step: Int) {
        let pane = reader.focusedPane
        if reader.isOnItsSide, !isCursorMarked { markup.selection = nil }

        // A line out of sight is not where anyone means to start.
        let isInView = pane.cursor != nil && pane.cursorOnScreen(pane.cursor) == pane.cursor
        if markup.selection == nil, isInView, reader.isOnItsSide { markCursor(extending: false) }
        reader.move(.lines(step))
        if reader.isOnItsSide { markCursor(extending: true) }
    }

    /// After the cursor moved. While marking, the lines up to the cursor are marked. Otherwise moving away lets go of them.
    func followCursor() {
        if !reader.isMarking { markup.selection = nil } else if reader.isOnItsSide { markCursor(extending: true) }
    }

    /// Makes sure something is marked where the cursor is, not where it was.
    private func markWhereTheCursorIs() {
        guard reader.focusedPane.cursor != nil, !isCursorMarked else { return }
        markup.selection = nil
        markCursor(extending: false)
    }

    private var isCursorMarked: Bool {
        guard
            let cursor = reader.focusedPane.cursor, let position = cursor.position,
            let file = reader.pullRequest.file(at: cursor.path)
        else { return false }
        return markup.selection?.passage(in: file)?.contains(position) == true
    }

    private func markCursor(extending: Bool) {
        guard let cursor = reader.focusedPane.cursor, let position = cursor.position else { return }

        // A comment is about one hunk, so marking stops where the hunk does and the cursor with it.
        if extending, let selection = markup.selection {
            let file = reader.pullRequest.file(at: selection.path)
            let marked = cursor.path == selection.path ? file.flatMap { selection.extended(to: position).passage(in: $0) } : nil

            if marked?.contains(position) != true {
                let isDownwards = marked?.lines.first?.id == selection.anchor
                let edge = (isDownwards ? marked?.lines.last?.id : marked?.lines.first?.id) ?? selection.head
                markup.mark(edge, in: selection.path, extending: true)
                return reader.show(DiffCursor(path: selection.path, position: edge, side: cursor.side), at: .anywhere)
            }
        }
        markup.mark(position, in: cursor.path, extending: extending)
    }

    func comment() {
        guard !isWriting, let review = desk.review else { return }
        markWhereTheCursorIs()
        writingPane = reader.focusedPane.id
        let file = markup.selection.flatMap { reader.pullRequest.file(at: $0.path) }
        markup.beginComment(in: review, reading: file)
        reader.isMarking = false
        // The comment is written under the last line, which may not be in view.
        if let draft = markup.draft { showDraft(draft) }
    }

    /// Writes about a file as a whole, at its top.
    func comment(on file: ChangedFile, in pane: ReadingPane) {
        begin(on: .file(file.path), in: pane)
    }

    /// Writes about everything at once, beside the diff.
    func commentOnPullRequest() { begin(on: .pullRequest, in: nil) }

    private func begin(on subject: Comment.Subject, in pane: ReadingPane?) {
        leaveDraft { [self] in
            guard let review = desk.review else { return }
            if let pane { reader.focus(pane) }
            writingPane = pane?.id
            reader.isMarking = false
            markup.beginComment(on: subject, in: review)
            if let draft = markup.draft { showDraft(draft) }
        }
    }

    /// - Parameter pane: Where to write it. Nil for a comment on the whole pull request.
    func edit(_ comment: Comment, in pane: ReadingPane?) {
        leaveDraft { [self] in
            guard let review = desk.review else { return }
            if let pane { reader.focus(pane) }
            writingPane = pane?.id
            markup.beginRewriting(comment, in: review)
        }
    }

    /// The comment the cursor is on. Under a line with several it is the one that was asked for.
    var currentComment: Comment? {
        guard let review = desk.review, let cursor = reader.focusedPane.cursor, let position = cursor.position else { return nil }
        // Nothing in the code is current while a comment beside it is.
        let asked = ownComments.first { $0.id == askedFor }
        return if let asked, isUnderCursor(asked) { asked } else { review.comment(on: position, in: cursor.path, leavingOut: commentsOnGitHub) }
    }

    private func isUnderCursor(_ comment: Comment) -> Bool {
        guard let place = place(of: comment) else { return false }
        return reader.focusedPane.cursor?.isAt(place.position, in: place.path) == true
    }

    private func place(of comment: Comment) -> DiffCursor? { place(of: comment.subject) }

    /// The line a comment is written under, or the first one of its file. A comment on the whole
    /// pull request is nowhere in the code.
    private func place(of subject: Comment.Subject) -> DiffCursor? {
        switch subject {
        case .lines(let passage): DiffCursor(path: passage.path, position: passage.lastPosition)
        case .file(let path): reader.start(of: path)
        case .pullRequest: nil
        }
    }

    /// Goes round the comments in reach, one by one where a line has several.
    private func moveToComment(backwards: Bool) {
        let paths = Set(reader.filesInReach.map(\.path))
        let comments = ownComments.filter { $0.subject.path.map(paths.contains) == true }

        if let current = currentComment, isUnderCursor(current), let index = comments.firstIndex(of: current) {
            return show(comments[(index + (backwards ? -1 : 1) + comments.count) % comments.count])
        }
        reader.moveToNext(of: comments.compactMap(place), backwards: backwards)
        askedFor = (backwards ? comments.last(where: isUnderCursor) : comments.first(where: isUnderCursor))?.id
    }

    private func copyLines() {
        markWhereTheCursorIs()
        defer {
            markup.selection = nil
            reader.isMarking = false
        }
        guard let selection = markup.selection, let file = reader.pullRequest.file(at: selection.path) else { return }
        selection.passage(in: file)?.lines.map(\.text).joined(separator: "\n").copy()
    }
}

extension String {
    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(self, forType: .string)
    }
}

extension FocusedValues {
    /// The session of the window in front, for the menus.
    @Entry var readingSession: ReadingSession?
}
