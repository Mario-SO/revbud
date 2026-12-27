import PullRequests
import Testing

struct WordChangesTests {
    @Test func marksTheWordsThatChanged() {
        #expect(marks(["let res = self.send(body).await?;"], ["let res = self.post(body).await?;"]) == [
            "let res = self.[send](body).await?;",
            "let res = self.[post](body).await?;",
        ])
    }

    @Test func marksWhatWasAddedInOneRange() {
        #expect(marks(["send(body)"], ["send(body, retries: 3)"]) == ["send(body)", "send(body[, retries: 3])"])
    }

    @Test func joinsChangesWithOnlyWhitespaceBetween() {
        #expect(marks(["return the red box here"], ["return the big hat here"]) == [
            "return the [red box] here", "return the [big hat] here",
        ])
    }

    @Test func marksWhitespaceWhenThatIsTheChange() {
        #expect(marks(["if(ready) {"], ["if (ready) {"]) == ["if(ready) {", "if[ ](ready) {"])
    }

    @Test func leavesLinesWithLittleInCommonUnmarked() {
        #expect(marks(["let backoff = Backoff::new();"], ["self.store.mark(job)"]) == [
            "let backoff = Backoff::new();", "self.store.mark(job)",
        ])
    }

    /// The same words in another order: nearly everything would be marked.
    @Test func leavesAShuffledLineUnmarked() {
        #expect(marks(["alpha beta gamma delta"], ["delta gamma beta alpha"]) == [
            "alpha beta gamma delta", "delta gamma beta alpha",
        ])
    }

    @Test func findsThePairWhenLinesWereAddedAround() {
        #expect(marks(
            ["let res = send(body);"],
            ["loop {", "    let res = send(&body);", "}"]
        ) == [
            "let res = send(body);",
            "loop {", "[    ]let res = send([&]body);", "}",
        ])
    }

    @Test func pairsEachLineWithItsOwn() {
        #expect(marks(
            ["case one = 1", "case two = 2"],
            ["case one = 10", "case two = 20"]
        ) == [
            "case one = [1]", "case two = [2]", "case one = [10]", "case two = [20]",
        ])
    }

    @Test func countsInUTF16() {
        let changes = changes(["say(\"👩‍👩‍👧\", one)"], ["say(\"👩‍👩‍👧\", two)"])

        #expect(changes[.old(1)] == [16..<19])
        #expect(changes[.new(1)] == [16..<19])
    }

    @Test func ignoresLinesThatWereOnlyRemovedOrOnlyAdded() {
        let file = file([
            .removed("let a = 1", old: 1), .unchanged("b", old: 2, new: 1), .added("let a = 2", new: 2),
        ])

        #expect(WordChanges(in: file)[.old(1)].isEmpty)
        #expect(WordChanges(in: file)[.new(2)].isEmpty)
    }

    @Test func leavesRewrittenBlocksAndEndlessLinesUnmarked() {
        let endless = Array(repeating: "a,", count: 300).joined()
        #expect(changes([endless + "b"], [endless + "c"])[.new(1)].isEmpty)

        let block = (1...41).map { "let a\($0) = " }
        #expect(changes(block.map { $0 + "1" }, block.map { $0 + "2" })[.new(1)].isEmpty)
    }

    /// Every line of one edit with its marks in brackets, the removed lines first.
    private func marks(_ removed: [String], _ added: [String]) -> [String] {
        let changes = changes(removed, added)

        return removed.enumerated().map { marked($1, changes[.old($0 + 1)]) }
            + added.enumerated().map { marked($1, changes[.new($0 + 1)]) }
    }

    private func marked(_ line: String, _ ranges: [Range<Int>]) -> String {
        var units = Array(line.utf16)
        for range in ranges.reversed() {
            units.insert(contentsOf: "]".utf16, at: range.upperBound)
            units.insert(contentsOf: "[".utf16, at: range.lowerBound)
        }
        return String(decoding: units, as: UTF16.self)
    }

    private func changes(_ removed: [String], _ added: [String]) -> WordChanges {
        WordChanges(in: file(
            removed.enumerated().map { .removed($1, old: $0 + 1) } + added.enumerated().map { .added($1, new: $0 + 1) }
        ))
    }

    private func file(_ lines: [DiffLine]) -> ChangedFile {
        ChangedFile(path: "a.rs", additions: 0, deletions: 0, content: .hunks([Hunk(lines: lines)]))
    }
}
