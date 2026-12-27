import Fixtures
import PullRequests
import Reading
import Testing

struct FileTreeTests {
    private let tree = FileTree(files(
        ".github/workflows/ci.yml", "src/api/v2/a.ts", "src/api/v2/b.ts", "src/z.ts", "src/y.ts", "README.md"
    ))

    @Test func joinsFoldersWithNothingElseInThemAndKeepsTheOrder() {
        #expect(outline(tree.rows()) == [
            "0 .github/workflows/", "1 ci.yml",
            "0 src/", "1 api/v2/", "2 a.ts", "2 b.ts", "1 z.ts", "1 y.ts",
            "0 README.md",
        ])
    }

    @Test func leavesOutWhatIsInAClosedFolder() {
        #expect(outline(tree.rows(closed: ["src/api/v2", ".github/workflows"])) == [
            "0 .github/workflows/", "0 src/", "1 api/v2/", "1 z.ts", "1 y.ts", "0 README.md",
        ])
        #expect(outline(tree.rows(closed: tree.folders)) == ["0 .github/workflows/", "0 src/", "0 README.md"])
    }

    @Test func aFolderAddsUpWhatIsBelowIt() throws {
        let patch = "@@ -1,1 +1,2 @@\n-a\n+b\n+c"
        let tree = FileTree([.fixture("src/a.ts", patch: patch), .fixture("src/api/b.ts", patch: patch)])

        guard case .folder(let src, _) = try #require(tree.rows().first) else {
            Issue.record("Not a folder")
            return
        }
        #expect(src.filePaths == ["src/a.ts", "src/api/b.ts"])
        #expect((src.additions, src.deletions) == (4, 2))
    }

    @Test func pointsAtTheClosedFolderAFileIsIn() {
        #expect(tree.rows().row(for: "src/api/v2/a.ts")?.id == "src/api/v2/a.ts")
        #expect(tree.rows(closed: ["src/api/v2"]).row(for: "src/api/v2/a.ts")?.id == "src/api/v2/")
        #expect(tree.rows(closed: ["src"]).row(for: "src/api/v2/a.ts")?.id == "src/")
        #expect(tree.rows().row(for: "gone.ts") == nil)
    }

    @Test func everyRowHasItsOwnIdentityWhateverTheOrder() {
        let rows = FileTree(files("a/b.ts", "c.ts", "a/d.ts", "c.ts/e.ts")).rows()
        #expect(Set(rows.map(\.id)).count == rows.count)
        #expect(outline(rows) == ["0 a/", "1 b.ts", "1 d.ts", "0 c.ts", "0 c.ts/", "1 e.ts"])
    }

    @Test func findsFilesByWordsThenByLetters() {
        let files = files("Browsing/FileSidebar.swift", "Reading/FileSection.swift", "Reading/DiffView.swift")
        #expect(files.found(by: "read file").map(\.name) == ["FileSection.swift"])
        #expect(files.found(by: "SIDE").map(\.name) == ["FileSidebar.swift"])
        #expect(files.found(by: "fsbar").map(\.name) == ["FileSidebar.swift"])
        #expect(files.found(by: " ").count == 3)
        #expect(files.found(by: "zzz").isEmpty)
    }

    private func outline(_ rows: [FileTree.Row]) -> [String] {
        rows.map { row in
            switch row {
            case .folder(let folder, _): "\(folder.depth) \(folder.name)/"
            case .file(let file, let depth): "\(depth) \(file.name)"
            }
        }
    }
}

private func files(_ paths: String...) -> [ChangedFile] {
    paths.map { .fixture($0, patch: "") }
}
