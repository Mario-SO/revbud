import PullRequests
import Testing

struct WholeFileTests {
    /// Line 3 became two lines, and line 10 is gone.
    private let file = ChangedFile(patch: "@@ -2,3 +2,4 @@ f()\n 2\n-3\n+3a\n+3b\n 4\n@@ -9,3 +10,2 @@ g()\n 9\n-10\n 11")
    private let text = "1\n2\n3a\n3b\n4\n5\n6\n7\n8\n9\n11\n12\n13\n"

    @Test func findsWhatTheDiffLeftOut() throws {
        let leftOut = try #require(file.linesLeftOut(of: text))

        #expect(leftOut.map(\.text) == ["1", "5", "6", "7", "8", "12", "13"])
        #expect(leftOut.map(\.newNumber) == [1, 6, 7, 8, 9, 12, 13])
        #expect(leftOut.map(\.oldNumber) == [1, 5, 6, 7, 8, 12, 13])
    }

    @Test func showsTheWholeFileAsOneRun() throws {
        let whole = file.showingEverything(try #require(file.linesLeftOut(of: text)))

        #expect(whole.hunks.count == 1)
        #expect(whole.hunks[0].lines.filter { $0.kind != .removed }.map(\.text).joined(separator: "\n") + "\n" == text)
        #expect(whole.gaps == [nil, nil])
        #expect((whole.additions, whole.deletions) == (file.additions, file.deletions))
    }

    @Test func joinsHunksThatMeet() throws {
        let leftOut = try #require(file.linesLeftOut(of: text))
        let more = file.showing(leftOut.filter { [6, 7].contains($0.newNumber) }, lineCount: 13)
        #expect(more.hunks.count == 2)
        #expect(more.gaps == [Gap(start: 1, count: 1, context: "f()"), Gap(start: 8, count: 2, context: "g()"), Gap(start: 12, count: 2)])

        let joined = more.showing(leftOut.filter { [8, 9].contains($0.newNumber) })
        #expect(joined.hunks.count == 1)
    }

    @Test func aLineOnItsOwnIsARunOfItsOwn() {
        let more = file.showing([.unchanged("7", old: 7, new: 8)])
        #expect(more.hunks.map(\.lines.count) == [5, 1, 3])
    }

    /// The text is of another commit, so its numbers would be wrong.
    @Test func refusesATextThatIsNotTheFile() {
        #expect(file.linesLeftOut(of: text.replacing("3b", with: "3c")) == nil)
        #expect(file.linesLeftOut(of: "1\n2\n") == nil)
    }

    @Test func doesNotKnowHowMuchComesAfterTheLastHunk() {
        #expect(ChangedFile(patch: "@@ -1,4 +1,4 @@\n-a\n+b\n 2\n 3\n 4").gaps == [nil, Gap(start: 5, count: nil)])
        // Fewer than three lines after a change means the file ends there.
        #expect(ChangedFile(patch: "@@ -1,3 +1,3 @@\n-a\n+b\n 2\n 3").gaps == [nil, nil])
    }

    @Test func leavesNothingOutOfANewFile() {
        let new = ChangedFile(patch: "@@ -0,0 +1,4 @@\n+a\n+b\n+c\n+d", change: .added)
        #expect(new.gaps == [nil, nil])
        #expect(new.linesLeftOut(of: "a\nb\nc\nd\n")?.isEmpty == true)
    }

    @Test func showsARenamedFileThatDidNotChange() throws {
        let renamed = ChangedFile(path: "b", previousPath: "a", change: .renamed, additions: 0, deletions: 0, content: .unavailable)
        let whole = renamed.showingEverything(try #require(renamed.linesLeftOut(of: "1\n2")))
        #expect(whole.hunks.map(\.lines) == [[.unchanged("1", old: 1, new: 1), .unchanged("2", old: 2, new: 2)]])
    }
}

struct WhitespaceTests {
    @Test func countsOnlyWhatIsNotWhitespace() {
        let file = ChangedFile(patch: "@@ -1,3 +1,5 @@\n-a()\n-b()\n+if x {\n+  a()\n+  c()\n+}\n z")
        let quiet = file.ignoringWhitespace()

        #expect(quiet.hunks.flatMap(\.lines) == [
            .added("if x {", new: 1), .unchanged("  a()", old: 1, new: 2), .removed("b()", old: 2),
            .added("  c()", new: 3), .added("}", new: 4), .unchanged("z", old: 3, new: 5),
        ])
        #expect((quiet.additions, quiet.deletions) == (3, 1))
    }

    @Test func leavesNothingWhenNothingElseChanged() {
        let file = ChangedFile(patch: "@@ -1,2 +1,2 @@\n-\ta\n+    a\n b")
        #expect(file.ignoringWhitespace().content == .hunks([]))
    }

    @Test func leavesAFileAloneWhenNothingInItIsWhitespaceOnly() {
        let file = ChangedFile(patch: "@@ -1,3 +1,3 @@\n a\n-b\n+c\n d\n@@ -20,3 +20,4 @@ f\n x\n+y\n z\n q")
        #expect(file.ignoringWhitespace() == file)
    }

    @Test func knowsEveryKindOfWhitespace() {
        let file = ChangedFile(patch: "@@ -1,3 +1,3 @@\n-\ta\u{A0}é\n-\tb\n+a é\n+b\u{0C}\n c")
        #expect(file.hunks.count == 1)
        #expect(file.ignoringWhitespace().content == .hunks([]))
    }

    @Test func keepsWhatACommentIsAbout() {
        let file = ChangedFile(patch: "@@ -1,2 +1,2 @@\n-\ta\n+    a\n b")
        #expect(file.ignoringWhitespace(keeping: [.old(1)]).hunks == file.hunks)
    }

    /// A long block that was only indented shows three lines around what is left, as Git does.
    @Test func letsGoOfWhatIsFarFromAChange() {
        let old = (1...20).map { "-\($0)" }, new = (1...20).map { "+  \($0)" } + ["+end"]
        let quiet = ChangedFile(patch: (["@@ -1,20 +1,21 @@"] + old + new).joined(separator: "\n")).ignoringWhitespace()

        #expect(quiet.hunks.flatMap(\.lines).map(\.newNumber) == [18, 19, 20, 21])
        #expect(quiet.gaps.first == Gap(start: 1, count: 17))
        let text = (1...20).map { "  \($0)" } + ["end"]
        #expect(quiet.linesLeftOut(of: text.joined(separator: "\n"))?.count == 17)
    }
}

private extension ChangedFile {
    init(patch: String, change: Change = .modified) {
        let hunks = UnifiedPatch.hunks(in: patch) ?? []
        if hunks.isEmpty { Issue.record("Invalid test patch") }
        let lines = hunks.flatMap(\.lines)
        self.init(
            path: "a.txt", change: change,
            additions: lines.count { $0.kind == .added }, deletions: lines.count { $0.kind == .removed },
            content: .hunks(hunks)
        )
    }
}
