import CoreGraphics
import Fixtures
import PullRequests
import Reading
import Testing

@MainActor
struct TabbedReaderTests {
    private let worker = "src/worker.rs"
    private let retry = "src/retry.rs"
    private let reader = Reader(.fixture(), files: PullRequest.fixture().files)

    private var pane: ReadingPane { reader.focusedPane }

    init() { reader.useTabs(true) }

    @Test func startsWithTheFileThatWasBeingReadAndGoesBackToTheScroll() {
        reader.useTabs(false)
        reader.show(DiffCursor(path: retry, position: .new(2)))
        reader.fold([worker], true)
        reader.useTabs(true)
        #expect(pane.tabs == FileTabs(retry))
        #expect(pane.content == .file(retry))
        #expect(pane.cursor?.position == .new(2))

        reader.useTabs(false)
        #expect(pane.content == .everything)
        #expect(pane.tabs.isEmpty)
        #expect(pane.cursor == DiffCursor(path: retry, position: .new(2)))
        #expect(reader.folded == [worker])
    }

    @Test func tabCommandsLeaveTheContinuousDiffAlone() {
        reader.useTabs(false)
        let cursor = DiffCursor(path: retry, position: .new(2))
        reader.show(cursor)
        reader.turnTab(by: 1)
        reader.turnTab(by: -1)
        reader.goToTab(1)
        #expect(pane.content == .everything)
        #expect(pane.path == retry)
        #expect(pane.cursor == cursor)
    }

    @Test func leavingTabsUnfoldsTheFileBeingRead() {
        reader.fold([worker], true)
        #expect(!reader.isFolded(worker, in: pane))
        reader.show(DiffCursor(path: worker, position: .new(13)))
        #expect(reader.folded == [worker])
        reader.useTabs(false)
        #expect(!reader.isFolded(worker, in: pane))
        #expect(pane.cursor?.position == .new(13))
    }

    @Test func everyTabKeepsItsPlace() {
        reader.show(DiffCursor(path: worker, position: .new(13)))
        pane.topOnScreen = { .init(cursor: DiffCursor(path: "src/worker.rs", position: .new(12)), share: 0.2) }
        reader.show(retry)
        #expect(pane.tabs.paths == [worker, retry])
        #expect(pane.jump?.placement == .top)

        // What is drawn still belongs to the first tab, which says nothing about this one.
        reader.move(.lines(1))
        reader.turnTab(by: 1)
        #expect(pane.cursor == DiffCursor(path: worker, position: .new(13)))
        #expect(pane.jump?.placement == .back(0.2))
        #expect(pane.jump?.cursor.position == .new(12))
        reader.goToTab(2)
        #expect(pane.cursor == DiffCursor(path: retry, position: .new(2)))
    }

    @Test func aClosedTabStartsOverWhenItOpensAgain() {
        reader.show(DiffCursor(path: retry, position: .new(3)))
        reader.closeTabs([retry], in: pane)
        #expect(pane.content == .file(worker))
        reader.show(retry)
        #expect(pane.cursor?.position == .new(1))
    }

    @Test func theNextFileAndTheNextMatchOpenTheirTab() async {
        reader.move(.files(1))
        #expect(pane.tabs == { var tabs = FileTabs(worker); tabs.open(retry); return tabs }())
        reader.move(.files(-1))
        #expect(pane.tabs.selected == worker)
        #expect(pane.tabs.paths.count == 2)

        reader.closeTabs([retry], in: pane)
        await reader.search(for: "base")
        reader.moveToMatch()
        #expect(pane.tabs.selected == retry)
        #expect(pane.cursor?.position == .new(2))
    }

    @Test func closingTheLastTabClosesThePaneUnlessItIsTheLastOne() {
        reader.split(towards: .right, showing: retry)
        #expect(pane.tabs == FileTabs(retry))
        reader.closeTabs([retry], in: pane)
        #expect(reader.openPanes.count == 1)

        reader.closeTabs([worker], in: pane)
        #expect(pane.content == .nothing)
        #expect(reader.currentFile == nil)
        reader.split(towards: .right)
        #expect(reader.openPanes.count == 1)
        reader.move(.lines(1))
        #expect(pane.cursor == nil)
        reader.move(.files(1))
        #expect(pane.tabs == FileTabs(worker))
    }

    @Test func anEmptyPaneGoesBackToEveryFile() {
        reader.closeTabs([worker], in: pane)
        reader.useTabs(false)
        #expect(pane.content == .everything)
        #expect(pane.path == worker)
    }

    @Test func splittingKeepsThePlace() {
        reader.show(DiffCursor(path: worker, position: .new(13)))
        reader.split(towards: .down)
        #expect(reader.openPanes.map(\.tabs) == [FileTabs(worker), FileTabs(worker)])
        #expect(pane.cursor?.position == .new(13))
    }

    @Test func aTabIsCarriedAlongItsRow() {
        reader.show(retry)
        reader.carry(.tab(retry, in: 0), to: .among(0, at: 0))
        #expect(reader.shownTabs(in: pane).paths == [retry, worker])
        #expect(reader.shownLayout == reader.layout)
        #expect(pane.tabs.paths == [worker, retry])
        reader.putBack()
        #expect(reader.shownTabs(in: pane).paths == [worker, retry])

        reader.carry(.tab(retry, in: 0), to: .among(0, at: 0))
        reader.land()
        #expect(pane.tabs.paths == [retry, worker])
        #expect(reader.carried == nil)
    }

    @Test func aTabMovesToAnotherPaneWithItsPlace() {
        reader.split(towards: .right, showing: retry)
        let right = pane
        reader.move(.lines(2))
        reader.carry(.tab(retry, in: right.id), to: .among(0, at: 0))
        reader.land()
        // It was the only one there.
        #expect(reader.openPanes.map(\.id) == [0])
        #expect(pane.tabs.paths == [retry, worker])
        #expect(pane.cursor?.position == .new(3))
    }

    @Test func aTabMakesAPaneOfItsOwn() throws {
        reader.show(DiffCursor(path: retry, position: .new(2)))
        reader.carry(.tab(retry, in: 0), to: .beside(0, .right))
        let shown = reader.shownLayout
        reader.land()
        #expect(reader.layout == shown)
        #expect(reader.openPanes.map(\.tabs) == [FileTabs(worker), FileTabs(retry)])
        #expect(pane.cursor?.position == .new(2))

        // Alone in its pane, it takes the pane along.
        let right = pane
        reader.carry(.tab(retry, in: right.id), to: .beside(0, .left))
        reader.land()
        #expect(reader.openPanes.map(\.id) == [right.id, 0])
        reader.carry(.tab(retry, in: right.id), to: .on(0))
        reader.land()
        #expect(reader.openPanes.map(\.tabs.paths) == [[worker, retry]])
        // Over its own side there is nowhere to go.
        reader.closeTabs([worker], in: pane)
        let before = reader.layout
        reader.carry(.tab(retry, in: 0), to: .beside(0, .up))
        reader.land()
        #expect(reader.layout == before)
        #expect(pane.tabs == FileTabs(retry))
    }

    @Test func aFileIsCarriedAmongTheTabs() {
        reader.carry(.file(retry), to: .among(0, at: 0))
        reader.land()
        #expect(pane.tabs.paths == [retry, worker])
        #expect(pane.content == .file(retry))
    }

    @Test func tabsFollowTheFilesOfANewRevision() {
        reader.show(retry)
        reader.split(towards: .right, showing: retry)
        let hidden = reader.files.filter { $0.path == worker }
        reader.read(reader.pullRequest, files: hidden)
        // Hidden is not gone.
        #expect(pane.tabs == FileTabs(retry))

        reader.read(reader.pullRequest.showing(hidden), files: hidden)
        #expect(reader.openPanes.map(\.tabs) == [FileTabs(worker)])
        reader.read(reader.pullRequest.showing([]), files: [])
        #expect(pane.content == .nothing)
    }

    @Test func thereIsNoWholeDiffInATab() {
        reader.toggleWholeDiff()
        #expect(pane.content == .file(worker))
        reader.foldAll(true)
        #expect(reader.folded.isEmpty)
    }

    @Test func landsAmongTheTabsOverAPane() {
        let bounds = CGRect(x: 0, y: 0, width: 600, height: 400)
        func landing(_ x: Double, _ y: Double) -> PaneLayout.Landing? {
            PaneLayout().landing(at: CGPoint(x: x, y: y), in: bounds, gap: 8, header: 36, tabs: 40, smallest: .zero) { _, x in x < 500 ? 1 : nil }
        }
        #expect(landing(300, 5) == .among(0, at: 1))
        // Beside the tabs, and on the header under them.
        #expect(landing(550, 5) == .on(0))
        #expect(landing(300, 70) == .on(0))
        #expect(landing(300, 80) == .beside(0, .up))
    }
}
