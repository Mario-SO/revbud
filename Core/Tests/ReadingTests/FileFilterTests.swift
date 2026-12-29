import Fixtures
import PullRequests
import Reading
import Testing

struct FileFilterTests {
    private let files = ["yarn.lock", "src/a.ts", "src/a.test.ts", "docs/a.md", "src/b.snap"]

    private func rest(_ filter: FileFilter, keeping kept: Set<String> = []) -> [String] {
        filter.files(in: .fixture(files: files), keeping: kept).map(\.path)
    }

    @Test func hidesNothingByItself() {
        #expect(rest(FileFilter()) == files)
    }

    @Test func hidesKindsAndPatterns() {
        #expect(rest(FileFilter(hiddenKinds: [.test, .generated])) == ["src/a.ts", "docs/a.md"])
        #expect(rest(FileFilter(hiddenPatterns: ["src/"])) == ["yarn.lock", "docs/a.md"])
    }

    @Test func hidesPathsInTheirRepository() {
        var filter = FileFilter()
        filter.hiddenPaths.hide("src/", in: "acme/relay")
        filter.hiddenPaths.hide("yarn.lock", in: "acme/other")
        #expect(rest(filter) == ["yarn.lock", "docs/a.md"])
    }

    @Test func keepsFilesWithComments() {
        #expect(rest(FileFilter(hiddenPatterns: ["src/"]), keeping: ["src/a.ts"]) == ["yarn.lock", "src/a.ts", "docs/a.md"])
    }

    @Test func leavesOutWhatWasReadUnlessItHasComments() {
        let left = FileFilter().files(in: .fixture(files: files), keeping: ["src/a.ts"], leavingOut: ["src/a.ts", "docs/a.md"])
        #expect(left.map(\.path) == ["yarn.lock", "src/a.ts", "src/a.test.ts", "src/b.snap"])
    }

    @Test func aBadPatternHidesNothing() {
        #expect(rest(FileFilter(hiddenPatterns: ["", "*", "!x"])) == files)
    }

    @Test func addsAPatternOnce() {
        var filter = FileFilter()
        filter.hide("*.snap")
        filter.hide("*.snap")
        #expect(filter.hiddenPatterns == ["*.snap"])
    }

    @Test(arguments: [
        ("src/a.ts", "*.ts"), ("src/a.test.ts", "*.test.ts"), ("a/__snapshots__/b.snap", "*.snap"),
        ("next.config.js", "*.config.js"), ("jquery.3.1.js", "*.js"),
        ("package-lock.json", "package-lock.json"), ("Makefile", "Makefile"), (".gitignore", ".gitignore"),
    ])
    func findsThePatternForSimilarFiles(path: String, pattern: String) {
        let file = ChangedFile.fixture(path, patch: "")
        #expect(file.patternForSimilarFiles == pattern)
        #expect(FileFilter(hiddenPatterns: [pattern]).files(in: .fixture(files: [path])).isEmpty)
    }
}
