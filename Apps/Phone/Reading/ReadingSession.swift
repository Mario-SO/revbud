import DesignSystem
import Foundation
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The review open on the phone. A tap, a pull or a word all end up here.
@Observable
final class ReadingSession {
    /// What the bar at the bottom is for right now, which decides how large it is.
    enum Moment: Hashable {
        /// Only where the reader is, to leave the screen to the code.
        case reading
        case tools
        /// The functions in this file, and then every file.
        case outline, map
        /// Lines are marked and wait for words.
        case marked
        case speaking, writing
        case comments
    }

    /// Where someone is reading.
    struct Place: Hashable {
        let path: String
        let entry: Outline.Entry?
    }

    /// What the tour waits for.
    enum Deed: Hashable { case pulledUp, marked, commented }

    let desk: ReviewDesk
    let reader: Reader
    let markup = Markup()
    let speech: Speech
    private(set) var moment = Moment.reading
    private(set) var place: Place?
    /// What a comment would be about when nothing is marked.
    private(set) var aim: Comment.Subject?
    /// Something worth saying once, for a moment.
    private(set) var news: String?
    /// What the review says when it is posted, kept while its sheet is closed.
    var words = ""
    var verdict = Verdict.comment
    /// Whether what was said on GitHub is under the lines it is about.
    var showsDiscussions = true
    /// Where the review that was just posted can be read, for a moment.
    private(set) var postedPage: URL?
    @ObservationIgnored var hasDone: (Deed) -> Void = { _ in }
    /// Only the diff knows what is in view.
    @ObservationIgnored var lookForAim: () -> Void = {}

    /// The files whose rest is on its way.
    @ObservationIgnored private var arriving: Set<String> = []
    @ObservationIgnored private var outlines: [String: (file: ChangedFile, outline: Outline)] = [:]
    @ObservationIgnored private var forgetting: Task<Void, Never>?

    init(_ review: Review, on desk: ReviewDesk, files: [ChangedFile], hearingWith dictation: any Dictation) {
        self.desk = desk
        reader = Reader(review.pullRequest, files: files)
        speech = Speech(dictation)
        place = files.first.map { Place(path: $0.path, entry: Outline(of: $0).entries.first) }
    }

    var isWriting: Bool { markup.draft != nil }

    func outline(of file: ChangedFile) -> Outline {
        if let known = outlines[file.path], known.file == file { return known.outline }
        let outline = Outline(of: file)
        outlines[file.path] = (file, outline)
        return outline
    }

    func say(_ words: String) {
        news = words
        forgetting?.cancel()
        forgetting = Task {
            guard (try? await Task.sleep(for: .seconds(3.5))) != nil else { return }
            news = nil
        }
    }
}

// MARK: - The bar

extension ReadingSession {
    func turn(to moment: Moment) {
        guard self.moment != moment else { return }
        self.moment = moment
        if moment == .outline || moment == .map { hasDone(.pulledUp) }
    }

    /// The code moves under the thumb, so the bar makes room, or comes back.
    func scrolled(down: Bool) {
        switch moment {
        case .tools, .outline, .map, .comments: if down { turn(to: .reading) }
        case .reading: if !down { turn(to: .tools) }
        case .marked, .speaking, .writing: break
        }
    }
}

// MARK: - Where the reader is

extension ReadingSession {
    /// The diff says which line is at reading height, and which change a comment would be about.
    func read(_ cursor: DiffCursor) {
        guard let file = reader.pullRequest.file(at: cursor.path) else { return }
        if reader.focusedPane.cursor != cursor { reader.place(cursor, in: reader.focusedPane) }

        let entries = outline(of: file)
        let place = Place(path: file.path, entry: cursor.position.flatMap(entries.entry) ?? entries.entries.first)
        if self.place != place { self.place = place }
    }

    func take(aim: Comment.Subject?) { if self.aim != aim { self.aim = aim } }

    func moveToChange(backwards: Bool) {
        let before = reader.focusedPane.cursor
        reader.move(.changes(backwards ? -1 : 1))
        guard let cursor = reader.focusedPane.cursor, cursor != before else {
            return say(backwards ? "This is the first change" : "This was the last change")
        }
        read(cursor)
    }

    func show(_ path: String, _ position: LinePosition? = nil) {
        if let position {
            reader.show(DiffCursor(path: path, position: position), at: .top)
        } else {
            reader.show(path)
        }
        if let cursor = reader.focusedPane.cursor { read(cursor) }
        turn(to: .reading)
    }

    func show(_ comment: Comment) {
        guard let path = comment.subject.path else { return edit(comment) }
        show(path, comment.passage?.lines.first?.id)
    }
}

// MARK: - More than the changes

extension ReadingSession {
    func open(_ gap: Gap, in path: String) {
        // A long gap opens bit by bit.
        let edge: GapEdge? = gap.count.map { $0 <= 40 } == true ? nil : gap.start == 1 ? .end : .start
        guard reader.needsText(of: path) else {
            if reader.isBeyondReach(path) { return say("There is no more of this file to show") }
            return reader.open(gap, in: path, from: edge)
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
                if reader.isBeyondReach(path) { return say("There is no more of this file to show") }
                reader.open(gap, in: path, from: edge)
            } catch {
                say(error.explanation)
            }
        }
    }
}

// MARK: - Marking

extension ReadingSession {
    /// A tap means the statement, not the one line under a finger that covers three.
    func tap(_ position: LinePosition, in path: String) {
        guard !isWriting else { return }
        if markup.selection?.path == path, markedPassage?.contains(position) == true { return unmark() }
        guard
            let file = reader.pullRequest.file(at: path),
            let passage = Passage(statementAt: position, in: file)
        else { return }

        markup.selection = Selection(passage)
        turn(to: .marked)
        hasDone(.marked)
    }

    func stroke(_ position: LinePosition, in path: String, isFirst: Bool) {
        guard !isWriting else { return }
        markup.mark(position, in: path, extending: !isFirst)
        turn(to: .marked)
    }

    func finishStroke() { if markup.selection != nil { hasDone(.marked) } }

    func unmark() {
        markup.selection = nil
        if moment == .marked { turn(to: .reading) }
    }

    var markedPassage: Passage? {
        guard let selection = markup.selection else { return nil }
        return reader.pullRequest.file(at: selection.path).flatMap(selection.passage)
    }

    /// What the microphone is about, always known before it listens.
    var subject: Comment.Subject? { markup.draft?.subject ?? markedPassage.map(Comment.Subject.lines) ?? aim }
}

private extension Selection {
    init(_ passage: Passage) { self.init(path: passage.path, anchor: passage.lines[0].id, head: passage.lastPosition) }
}

// MARK: - Commenting

extension ReadingSession {
    func speak() {
        if markup.draft == nil {
            lookForAim()
            begin(on: subject)
        }
        guard let draft = markup.draft else { return }
        turn(to: .speaking)
        speech.start(after: draft.text, expecting: names)
    }

    /// Puts down what was heard. Without any words there is nothing to keep.
    func keepSpoken() {
        guard moment == .speaking else { return }
        Task {
            let heard = await speech.finish()
            guard moment == .speaking, markup.draft != nil else { return }
            guard !heard.isEmpty else { return cancel() }
            markup.draft?.text = heard
            save()
        }
    }

    func write() {
        if markup.draft == nil { begin(on: subject) }
        guard markup.draft != nil else { return }
        if moment == .speaking {
            markup.draft?.text = speech.words
            Task {
                let (before, heard) = (speech.words, await speech.finish())
                // Unless the person has gone on typing.
                if markup.draft?.text == before { markup.draft?.text = heard }
            }
        }
        turn(to: .writing)
    }

    func save() {
        let isNew = markup.draft?.comment == nil && markup.draft?.isWritten == true
        markup.save(to: desk)
        turn(to: .reading)
        if isNew { hasDone(.commented) }
    }

    /// Lets go of the words. The lines stay marked, for another try.
    func cancel() {
        speech.cancel()
        let draft = markup.draft
        markup.clear()
        markup.selection = draft?.comment == nil ? draft?.passage.map { Selection($0) } : nil
        turn(to: markup.selection == nil ? .reading : .marked)
    }

    func edit(_ comment: Comment) {
        guard !isWriting, let review = desk.review else { return }
        markup.beginRewriting(comment, in: review)
        turn(to: .writing)
    }

    func comment(on subject: Comment.Subject) {
        guard !isWriting else { return }
        begin(on: subject)
        write()
    }

    func delete(_ id: Comment.ID) {
        desk.remove(id)
        markup.clear()
        turn(to: .reading)
    }

    private func begin(on subject: Comment.Subject?) {
        guard let subject, let review = desk.review else { return }
        markup.beginComment(on: subject, in: review)
    }

    /// The names that may come up: those in the lines first, then those around them.
    private var names: CodeNames {
        guard
            let subject = markup.draft?.subject, let path = subject.path, let file = reader.pullRequest.file(at: path)
        else { return CodeNames(in: []) }
        let lines = subject.passage?.lines ?? []
        let around = lines.first.flatMap { outline(of: file).entry(at: $0.id) }?.lines
        return CodeNames(in: lines + (around ?? Array(file.hunks.flatMap(\.lines).prefix(200))))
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
}

// MARK: - Posting

extension ReadingSession {
    /// Only ever called when the person has just pressed the button for it. Returns where it can be read.
    func post(_ review: ReviewToPost) async -> URL? {
        guard UserDefaults.standard.object(forKey: PostingPreference.isOn) as? Bool ?? true,
              let page = try? await desk.post(review) else { return nil }
        words = ""
        verdict = .comment
        postedPage = page
        Task {
            // GitHub's copy then takes the place of the comments here.
            if showsDiscussions || desk.conversation != nil { await desk.readConversation() }
            try? await Task.sleep(for: .seconds(5))
            if postedPage == page { postedPage = nil }
        }
        return page
    }
}
