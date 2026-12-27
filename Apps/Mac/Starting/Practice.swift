import Observation
import PullRequests
import Reading
import Reviews
import SwiftUI

/// A review of the sample, on a desk of its own. It is the real thing: the same session, keys and
/// comments as in any review, only not saved.
@Observable
final class Practice {
    /// What the tour asks for.
    enum Step: Hashable {
        case lines, changes, files
        case sweeping, marking, dragging
        case commenting, saving
        case copying
    }

    let desk = ReviewDesk(source: SampleSource(), library: ForgetfulLibrary())
    private(set) var session: ReadingSession?
    /// How often each key was pressed on this page, by its name in `KeyBinding`.
    private(set) var presses: [String: Int] = [:]
    /// Steps stay done, whatever happens to the marks and comments they were done with.
    private(set) var done: Set<Step> = []

    func prepare() async {
        guard session == nil else { return }
        await desk.open(SamplePullRequest.link)
        guard let review = desk.review else { return }

        let session = ReadingSession(review, on: desk, files: review.pullRequest.files)
        session.mayPerform = { [weak self] in self?.follow($0) ?? true }
        self.session = session
    }

    /// Whether what a page asks for has been done.
    func isDone(with page: TourPage) -> Bool {
        switch page {
        case .moving: done.isSuperset(of: [.lines, .changes, .files])
        // Three ways to do the same thing. Nobody needs all of them.
        case .marking: !done.isDisjoint(with: [.sweeping, .marking, .dragging])
        case .commenting: done.contains(.saving)
        case .handingOver: done.contains(.copying)
        default: true
        }
    }
}

// MARK: - Following along

extension Practice {
    /// Notes a key, and lets it through if it is about the sample alone.
    private func follow(_ command: ReadingCommand) -> Bool {
        let once = command.once
        guard once.staysInDiff else { return false }

        if let binding = KeyBinding.all.first(where: { $0.command == once }) { presses[binding.keys, default: 0] += 1 }
        switch once {
        case .move(.lines):
            if session?.reader.isMarking == true { done.insert(.marking) }
            if presses["j"] != nil, presses["k"] != nil { done.insert(.lines) }
        case .move(.changes): done.insert(.changes)
        case .move(.files): done.insert(.files)
        case .markLines: done.insert(.sweeping)
        default: break
        }
        return true
    }

    /// What the pointer does has no key to follow, so these look at what came of it.
    func noticeMarks() {
        guard let markup = session?.markup else { return }
        if markup.draft != nil { done.insert(.commenting) }
        guard let selection = markup.selection, selection.anchor != selection.head else { return }
        if NSEvent.pressedMouseButtons & 1 == 1 { done.insert(.dragging) }
    }

    func noticeComments() { if desk.review?.comments.isEmpty == false { done.formUnion([.commenting, .saving]) } }

    func noticeCopy() { if session?.copied != nil { done.insert(.copying) } }
}

// MARK: - Setting the scene

extension Practice {
    /// Gets the sample ready for a page, which may come after pages that were skipped.
    func prepare(for page: TourPage) {
        presses = [:]
        guard let session, let review = desk.review else { return }

        switch page {
        case .marking where session.markup.selection == nil && !session.isWriting && review.comments.isEmpty:
            showLoop()
        case .handingOver where !session.isWriting && review.comments.isEmpty:
            commentOnLoop()
        default: break
        }
    }

    private func showLoop() {
        session?.reader.show(DiffCursor(path: SamplePullRequest.loopPath, position: .new(SamplePullRequest.loop.lowerBound)))
    }

    private func commentOnLoop() {
        let (start, end) = (SamplePullRequest.loop.lowerBound, SamplePullRequest.loop.upperBound)
        guard
            let file = desk.review?.pullRequest.file(at: SamplePullRequest.loopPath),
            let passage = Passage(in: file, from: .new(start), to: .new(end))
        else { return }
        desk.comment(on: .lines(passage), saying: SamplePullRequest.comment)
    }

    /// Reviews the sample by itself, for the first page: goes to the loop, marks it and writes.
    func play(atOnce: Bool) async {
        await prepare()
        guard let session, desk.review?.comments.isEmpty == true else { return }
        if atOnce { return commentOnLoop() }

        func wait(_ milliseconds: Int) async -> Bool { (try? await Task.sleep(for: .milliseconds(milliseconds))) != nil }

        guard await wait(1100) else { return }
        // Removed lines come first, so the loop is a few rows further down than its number says.
        while session.reader.focusedPane.cursor?.position != .new(SamplePullRequest.loop.lowerBound) {
            session.perform(.move(.lines(1)))
            guard await wait(75) else { return }
        }
        guard await wait(250) else { return }
        for _ in SamplePullRequest.loop.dropLast() {
            session.perform(.markLines(1))
            guard await wait(110) else { return }
        }
        guard await wait(350) else { return }
        session.perform(.comment)
        guard await wait(350) else { return }
        for letter in SamplePullRequest.comment {
            session.markup.draft?.text.append(letter)
            guard await wait(letter == "." ? 260 : 24) else { return }
        }
        guard await wait(450) else { return }
        session.markup.save(to: desk)
    }
}

private extension ReadingCommand {
    /// Without the number typed before it: `5j` is `j`.
    var once: ReadingCommand {
        switch self {
        case .move(.lines(let step)): .move(.lines(step.signum()))
        case .move(.changes(let step)): .move(.changes(step.signum()))
        case .move(.files(let step)): .move(.files(step.signum()))
        case .markLines(let step): .markLines(step.signum())
        default: self
        }
    }

    /// Whether it does nothing outside the sample. The others open things, arrange the window or
    /// change a setting that would still be changed after the tour.
    var staysInDiff: Bool {
        switch self {
        case .move, .movePages, .centre, .mark, .markLines, .comment, .commentOnFile, .editComment, .moveToComment,
             .copyLines, .toggleViewed, .toggleFold, .showKeys, .cancel: true
        default: false
        }
    }
}
