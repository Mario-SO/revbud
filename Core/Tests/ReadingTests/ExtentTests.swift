import Fixtures
import Observation
import PullRequests
import Reading
import Testing

@MainActor
struct ExtentTests {
    private let path = "a.txt"
    /// Line 40 of 80 changed.
    private let pullRequest = PullRequest(patch: "@@ -37,7 +37,7 @@\n 37\n 38\n 39\n-old\n+40\n 41\n 42\n 43")
    private let text = (1...80).map(String.init).joined(separator: "\n") + "\n"

    @Test func opensAGapFromEitherEnd() throws {
        let reader = reader()
        #expect(reader.needsText(of: path))
        reader.take(text, of: path)

        reader.open(try #require(gaps(reader)[0]), in: path, from: .end)
        #expect(gaps(reader)[0] == Gap(start: 1, count: 16))
        reader.open(try #require(gaps(reader)[0]), in: path, from: .start)
        #expect(gaps(reader) == [nil, Gap(start: 44, count: 37)])
        reader.open(try #require(gaps(reader)[1]), in: path)
        #expect(gaps(reader) == [nil, nil])
    }

    @Test func theCursorMovesOverWhatWasOpened() {
        let reader = reader()
        reader.move(.lines(1))
        reader.move(.toBottom)
        #expect(reader.focusedPane.cursor?.position == .new(43))
        reader.take(text, of: path)
        reader.openAroundCursor()
        reader.move(.lines(1))

        #expect(reader.focusedPane.cursor?.position == .new(44))
    }

    @Test func showsWholeFilesUnlessAFileIsAnException() {
        let reader = reader()
        reader.take(text, of: path)
        reader.showWhole(path, true)
        #expect(count(reader) == 81)

        reader.showsWholeFiles = true
        #expect(reader.isWhole(path) == false)
        reader.showWhole(path, true)
        #expect(count(reader) == 81)
        reader.showWhole(path, false)
        #expect(count(reader) == 8)
    }

    @Test func theCursorStaysCloseWhenItsLineGoesAway() {
        let reader = reader()
        reader.take(text, of: path)
        reader.showWhole(path, true)
        reader.move(.lines(1))
        reader.move(.toBottom)
        #expect(reader.focusedPane.cursor?.position == .new(80))
        reader.showWhole(path, false)

        #expect(reader.focusedPane.cursor?.position == .new(43))
        #expect(reader.focusedPane.jump?.cursor.position == .new(43))
    }

    @Test func remembersThatThereIsNoText() {
        let reader = reader()
        reader.take("something else", of: path)
        #expect(reader.isBeyondReach(path))
        #expect(!reader.needsText(of: path))
        #expect(count(reader) == 8)
    }

    @Test func alwaysShowsWhatCommentsAreAbout() {
        let reader = reader()
        reader.keep([path: [.unchanged("5", old: 5, new: 5)]])
        #expect(reader.pullRequest.files[0].hunks.map(\.lines.count) == [1, 8])
        reader.keep([:])
        #expect(count(reader) == 8)
    }

    @Test func hidesWhitespaceAndComesBack() {
        let spaces = PullRequest(patch: "@@ -1,2 +1,2 @@\n-a\n+ a\n b")
        let reader = Reader(spaces, files: spaces.files)
        reader.ignoresWhitespace = true
        #expect(reader.files[0].hunks.isEmpty)
        reader.ignoresWhitespace = false
        #expect(reader.pullRequest == spaces)
    }

    /// Each file is remembered the way it was shown last.
    @Test func showsACommentedLineWithoutWhitespaceToo() {
        let spaces = PullRequest(patch: "@@ -1,2 +1,2 @@\n-a\n+ a\n b")
        let reader = Reader(spaces, files: spaces.files)
        reader.ignoresWhitespace = true
        #expect(count(reader) == 0)
        reader.keep([path: [.removed("a", old: 1)]])
        #expect(count(reader) == 3)
        reader.ignoresWhitespace = false
        reader.keep([:])
        reader.ignoresWhitespace = true
        #expect(count(reader) == 0)
    }

    @Test func forgetsHowFilesLookedAtAnotherCommit() {
        let reader = reader()
        reader.take(text, of: path)
        reader.showWhole(path, true)
        let next = PullRequest(patch: "@@ -1,1 +1,1 @@\n-1\n+one", revision: "8d1f0ac")
        reader.read(next, files: next.files)
        #expect(count(reader) == 2)
        #expect(reader.needsText(of: path))
    }

    @Test func nobodyHearsOfTheSameQuotedLines() {
        let reader = reader()
        reader.keep([path: [.unchanged("5", old: 5, new: 5)]])
        let hears = Hears()
        withObservationTracking {
            _ = (reader.files, reader.pullRequest, reader.isWhole(path))
        } onChange: { hears.something = true }
        reader.keep([path: [.unchanged("5", old: 5, new: 5)]])
        #expect(!hears.something)
        reader.keep([:])
        #expect(hears.something)
    }

    private func reader() -> Reader { Reader(pullRequest, files: pullRequest.files) }
    private func gaps(_ reader: Reader) -> [Gap?] { reader.files[0].gaps }
    private func count(_ reader: Reader) -> Int { reader.files[0].hunks.reduce(0) { $0 + $1.lines.count } }
}

private final class Hears: @unchecked Sendable { var something = false }

private extension PullRequest {
    init(patch: String, revision: String? = nil) {
        let relay = PullRequest.fixture()
        self.init(
            link: relay.link, title: "", author: "", base: relay.base, head: revision.map { Branch(name: "a", revision: Revision($0)) } ?? relay.head,
            files: [.fixture("a.txt", patch: patch)]
        )
    }
}
