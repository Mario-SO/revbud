import Reading
import Testing

struct FileTabsTests {
    /// Three tabs, with the middle one showing.
    private var tabs: FileTabs {
        var tabs = FileTabs("a")
        ["b", "c"].forEach { tabs.open($0) }
        tabs.open("b")
        return tabs
    }

    @Test func opensAfterTheSelectedTabAndOnlyOnce() {
        var tabs = tabs
        tabs.open("new")
        #expect(tabs.paths == ["a", "b", "new", "c"])
        tabs.open("a")
        #expect(tabs.paths == ["a", "b", "new", "c"])
        #expect(tabs.selected == "a")
    }

    @Test(arguments: [("b", "c"), ("a", "b"), ("c", "b")])
    func closingLeavesTheNeighbour(_ closed: String, _ selected: String) {
        var tabs = tabs
        tabs.close(closed)
        #expect(tabs.selected == selected)
    }

    @Test func closingTheLastTabInTheRowGoesBackOne() {
        var tabs = tabs
        tabs.open("c")
        tabs.close("c")
        #expect(tabs.selected == "b")
        tabs.close("b")
        tabs.close("a")
        #expect(tabs.isEmpty && tabs.selected == nil)
        tabs.turn(by: 1)
        tabs.select(number: 1)
        #expect(tabs == FileTabs())
    }

    @Test(arguments: [("a", 2, ["b", "c", "a"]), ("c", 0, ["c", "a", "b"]), ("b", 1, ["a", "b", "c"]), ("new", 9, ["a", "b", "c", "new"])])
    func putsATabWhereItIsAskedFor(_ path: String, _ index: Int, _ paths: [String]) {
        var tabs = tabs
        tabs.open(path, at: index)
        #expect(tabs.paths == paths)
        #expect(tabs.selected == path)
    }

    @Test func turnsRoundAndRound() {
        var tabs = tabs
        tabs.turn(by: 2)
        #expect(tabs.selected == "a")
        tabs.turn(by: -4)
        #expect(tabs.selected == "c")
        tabs.select(number: 99)
        #expect(tabs.selected == "c")
        tabs.select(number: 1)
        #expect(tabs.selected == "a")
    }

    @Test func namesTellFilesApart() {
        let names = TabName.names(of: ["index.ts", "web/a/index.ts", "web/b/index.ts", "api/b/index.ts", "web/main.ts"])
        #expect(names["index.ts"].map { $0.folder == nil } == true)
        #expect(names["web/a/index.ts"]?.folder == "a")
        #expect(names["web/b/index.ts"]?.folder == "web/b")
        #expect(names["api/b/index.ts"]?.folder == "api/b")
        #expect(names["web/main.ts"].map { $0.file == "main.ts" && $0.folder == nil } == true)
        // One folder is the end of the other.
        #expect(TabName.names(of: ["b/x", "a/b/x"])["b/x"]?.folder == "b")
    }

    @Test func tabsShareTheRoomUntilTheyAreTooNarrow() {
        let row = TabRow(count: 3, width: 600)
        #expect(row.tabWidth == 200)
        #expect([-5, 199, 200, 900].map(row.index) == [0, 0, 1, 2])
        #expect(TabRow(count: 10, width: 600).length == 10 * TabRow.smallestTab)
        #expect(TabRow(count: 0, width: 600).index(at: 50) == 0)
    }
}
