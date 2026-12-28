import Observation
import PullRequests
import Reviews

/// A review of the sample, on a desk of its own. It is the real thing, only not saved.
@Observable
final class Practice {
    let desk = ReviewDesk(source: SampleSource(), library: ForgetfulLibrary())
    private(set) var done: Set<ReadingSession.Deed> = []
    @ObservationIgnored private var session: ReadingSession?

    func prepare() async { if desk.review == nil { await desk.open(SamplePullRequest.link) } }

    func follow(_ session: ReadingSession) {
        self.session = session
        session.hasDone = { [weak self] in self?.done.insert($0) }
    }

    /// Reviews the sample by itself, for the first page: marks the loop, and says what is wrong.
    func play(atOnce: Bool) async {
        func wait(_ milliseconds: Int) async -> Bool { (try? await Task.sleep(for: .milliseconds(milliseconds))) != nil }

        await prepare()
        while session == nil { guard await wait(50) else { return } }
        guard let session, desk.review?.comments.isEmpty == true else { return }
        let path = SamplePullRequest.loopPath, loop = SamplePullRequest.loop

        if atOnce {
            guard let file = desk.review?.pullRequest.file(at: path), let passage = Passage(in: file, from: .new(loop.lowerBound), to: .new(loop.upperBound)) else { return }
            return desk.comment(on: .lines(passage), saying: SamplePullRequest.comment)
        }
        guard await wait(1200) else { return }
        for line in loop {
            session.stroke(.new(line), in: path, isFirst: line == loop.lowerBound)
            guard await wait(120) else { return }
        }
        guard await wait(650) else { return }
        session.speak()
        while session.speech.words != SamplePullRequest.comment { guard await wait(100) else { return } }
        guard await wait(700) else { return }
        session.keepSpoken()
    }
}

/// Hears the sample's comment, whoever is in the room.
struct RehearsedDictation: Dictation {
    func listen(in language: String?, expecting names: [String]) -> AsyncThrowingStream<Heard, any Error> {
        AsyncThrowingStream { answers in
            let work = Task {
                answers.yield(.started)
                let words = SamplePullRequest.comment.split(separator: " ")
                for step in 0..<(words.count * 4 + 6) {
                    guard (try? await Task.sleep(for: .milliseconds(62))) != nil else { return }
                    let said = min(max(step - 5, 0) / 4 + (step > 5 ? 1 : 0), words.count)
                    answers.yield(.words(words.prefix(said).joined(separator: " ")))
                    answers.yield(.loudness(said < words.count && step > 3 ? .random(in: 0.25...0.95) : 0.06))
                }
                answers.finish()
            }
            answers.onTermination = { _ in work.cancel() }
        }
    }

    func stop() async {}
    func languages() async -> [String] { [] }
}
