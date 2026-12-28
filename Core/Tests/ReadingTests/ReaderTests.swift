import Fixtures
import PullRequests
import Reading
import Testing

@MainActor
struct ReaderTests {
    private let reader = Reader(.fixture(), files: PullRequest.fixture().files)

    private var cursor: DiffCursor? { reader.focusedPane.cursor }

    @Test func startsAtTheFirstLineAndWalksThroughFiles() {
        reader.move(.lines(1))
        #expect(cursor?.position == .new(10))
        reader.move(.changes(1))
        #expect(cursor?.position == .old(11))
        reader.move(.files(1))
        #expect(cursor == DiffCursor(path: "src/retry.rs", position: .new(1)))
        #expect(reader.focusedPane.jump?.placement == .top)
        reader.move(.lines(-1))
        #expect(cursor == DiffCursor(path: "src/worker.rs", position: .new(15)))
    }

    @Test func goesToALineByNumber() {
        reader.move(.lines(1))
        reader.move(.toLine(13))
        #expect(cursor?.position == .new(13))
        reader.move(.toLine(9000))
        #expect(cursor?.position == .new(15))
    }

    @Test func staysOnItsSideOfASplitDiff() {
        reader.isSplitDiff = true
        reader.move(.lines(1))
        reader.move(.toSide(.old))
        reader.move(.lines(1))
        #expect(cursor?.position == .old(11))
        reader.move(.toSide(.new))
        #expect(cursor?.position == .new(11))
        reader.move(.lines(1))
        reader.move(.toSide(.old))
        #expect(cursor?.position == .new(12))
    }

    @Test func stopsOnceAtAFoldedFile() {
        reader.fold(["src/worker.rs"], true)
        reader.move(.lines(1))
        #expect(cursor == DiffCursor(path: "src/worker.rs"))
        reader.move(.lines(1))
        #expect(cursor == DiffCursor(path: "src/retry.rs", position: .new(1)))
    }

    @Test func opensAFileBesideTheDiffAndMovesBetweenPanes() {
        reader.split(towards: .right, showing: "src/retry.rs")
        #expect(reader.openPanes.count == 2)
        #expect(reader.currentFile?.path == "src/retry.rs")

        reader.focus(.left)
        #expect(reader.focusedPane.content == .everything)
        reader.focus(.left)
        #expect(reader.isInFileList)
    }

    @Test func showsWhereSomethingCarriedWillLand() throws {
        reader.carry(.file("src/retry.rs"), to: .beside(0, .right))
        let shown = reader.shownLayout
        let new = try #require(reader.landingPane)
        #expect(reader.openPanes.count == 1)

        reader.land()
        #expect(reader.layout == shown)
        #expect(reader.focusedPane.id == new)
        #expect(reader.focusedPane.content == .file("src/retry.rs"))
        #expect(reader.carried == nil)

        reader.carry(.pane(new), to: .on(0))
        reader.land()
        #expect(reader.layout.panes == [new, 0])
    }

    @Test func puttingSomethingBackChangesNothing() {
        reader.split(towards: .right)
        let before = reader.layout
        reader.carry(.pane(0), to: .along(.down))
        #expect(reader.shownLayout != before)
        reader.carry(.pane(0), to: .beside(0, .down))
        #expect(reader.shownLayout == before)
        reader.carry(.pane(0), to: .along(.down))
        reader.putBack()
        reader.land()
        #expect(reader.layout == before)
    }

    @Test func nextFileTurnsThePageOfAPaneWithOneFile() {
        reader.show("src/worker.rs")
        reader.toggleWholeDiff()
        reader.move(.files(1))
        #expect(reader.focusedPane.content == .file("src/retry.rs"))
        reader.toggleWholeDiff()
        #expect(reader.focusedPane.content == .everything)
        #expect(cursor?.path == "src/retry.rs")
    }

    @Test func keepsTheLastPane() {
        #expect(!reader.close(reader.focusedPane))
        reader.split(towards: .down)
        #expect(reader.close(reader.focusedPane))
        #expect(reader.openPanes.count == 1)
    }

    @Test func goesRoundTheMatches() async {
        await reader.search(for: "self")
        #expect(reader.matches?.places.count == 5)
        reader.moveToMatch()
        #expect(cursor?.position == .old(11))
        reader.moveToMatch(backwards: true)
        #expect(cursor == DiffCursor(path: "src/retry.rs", position: .new(2)))
        reader.moveToMatch()
        #expect(cursor?.position == .old(11))
    }

    @Test func capitalsMatterOnlyWhenTyped() async {
        await reader.search(for: "backoff")
        #expect(reader.matches?.places.count == 1)
        #expect(reader.matches?.ranges(at: .new(11), in: "src/worker.rs").count == 2)
        await reader.search(for: "Backoff")
        #expect(reader.matches?.ranges(at: .new(11), in: "src/worker.rs").count == 1)
    }

    @Test func leavesHiddenFilesAndKeepsThePaneOpenOnOne() throws {
        reader.split(towards: .right, showing: "src/worker.rs")
        let rest = reader.files.filter { $0.path == "src/retry.rs" }
        reader.read(reader.pullRequest, files: rest)

        #expect(reader.focusedPane.content == .file("src/worker.rs"))
        #expect(reader.openPanes[0].path == "src/retry.rs")

        // The hidden file still has a place, so the next one can be found from it.
        reader.move(.files(1))
        #expect(reader.focusedPane.content == .file("src/retry.rs"))
    }

    @Test func foldingEverythingKeepsThePlaceInEveryPane() {
        reader.show("src/retry.rs")
        reader.split(towards: .right)
        reader.show("src/worker.rs")
        reader.foldAll(true)

        reader.focusNextPane()
        #expect(cursor == DiffCursor(path: "src/retry.rs"))
        reader.move(.lines(-1))
        #expect(cursor == DiffCursor(path: "src/worker.rs"))
    }

    /// The way through the diff is kept from one key to the next, and has to change with it.
    @Test func movesThroughWhatIsShownNow() {
        reader.move(.lines(1))
        reader.fold(["src/retry.rs"], true)
        reader.move(.toBottom)
        #expect(cursor == DiffCursor(path: "src/retry.rs"))

        reader.fold(["src/retry.rs"], false)
        reader.move(.toBottom)
        #expect(cursor == DiffCursor(path: "src/retry.rs", position: .new(3)))

        reader.move(.toTop)
        reader.move(.lines(1))
        #expect(cursor?.position == .old(11))
        reader.isSplitDiff = true
        reader.move(.lines(1))
        #expect(cursor?.position == .new(12))

        reader.read(reader.pullRequest, files: [reader.files[0]])
        reader.move(.toBottom)
        #expect(cursor == DiffCursor(path: "src/worker.rs", position: .new(15)))
    }

    @Test func everyPaneHasItsOwnWay() {
        reader.move(.lines(1))
        let whole = reader.focusedPane
        reader.split(towards: .right, showing: "src/worker.rs")
        reader.move(.toBottom)
        #expect(cursor == DiffCursor(path: "src/worker.rs", position: .new(15)))
        reader.focus(whole)
        reader.move(.toBottom)
        #expect(cursor == DiffCursor(path: "src/retry.rs", position: .new(3)))
    }

    @Test func findsMatchesInLinesThatCameLater() async {
        await reader.search(for: "unseen")
        #expect(reader.matches?.places.isEmpty == true)
        reader.keep(["src/worker.rs": [.unchanged("unseen", old: 1, new: 1)]])
        #expect(reader.matches?.places == [DiffCursor(path: "src/worker.rs", position: .new(1))])
        reader.keep([:])
        #expect(reader.matches?.places.isEmpty == true)
    }

    @Test func countsTheOldLinesOfADeletedFile() {
        let gone = ChangedFile.fixture("gone.rs", patch: "@@ -1,3 +0,0 @@\n-one\n-two\n-three")
        reader.read(reader.pullRequest.showing([gone]), files: [gone])
        reader.move(.lines(1))
        reader.move(.toLine(2))
        #expect(cursor?.position == .old(2))
    }

    @Test func knowsWhenItsSideOfASplitDiffIsBlank() {
        reader.isSplitDiff = true
        reader.move(.lines(1))
        reader.move(.toSide(.old))
        #expect(reader.isOnItsSide)
        reader.move(.toLine(12))
        #expect(cursor?.position == .new(12))
        #expect(!reader.isOnItsSide)
        reader.move(.toSide(.new))
        #expect(reader.isOnItsSide)
    }

    @Test(.timeLimit(.minutes(1))) func goesThroughThousandsOfMatches() async {
        let patch = "@@ -0,0 +1,20000 @@\n" + repeatElement("+match", count: 20_000).joined(separator: "\n")
        let long = ChangedFile.fixture("long.txt", patch: patch)
        reader.read(reader.pullRequest.showing([long]), files: [long])
        await reader.search(for: "match")
        reader.moveToMatch()
        reader.moveToMatch()
        #expect(reader.matches?.places.count == 20_000)
    }
}
