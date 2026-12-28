import PullRequests
import Testing

struct UnifiedPatchTests {
    @Test func numbersEachSideOfTheDiff() throws {
        let hunks = try #require(UnifiedPatch.hunks(in: """
            @@ -40,3 +40,4 @@ impl Worker
             let a = 1;
            -let b = 2;
            +let b = 3;
            +let c = 4;
             done()
            """))

        #expect(hunks.count == 1)
        #expect(hunks[0].context == "impl Worker")
        #expect(hunks[0].lines == [
            .unchanged("let a = 1;", old: 40, new: 40),
            .removed("let b = 2;", old: 41),
            .added("let b = 3;", new: 41),
            .added("let c = 4;", new: 42),
            .unchanged("done()", old: 42, new: 43),
        ])
    }

    @Test func readsSeveralHunksAndOmittedCounts() {
        let hunks = UnifiedPatch.hunks(in: "@@ -1 +1 @@\n-a\n+b\n@@ -9 +9 @@\n-c\n+d")

        #expect(hunks?.map(\.lines) == [
            [.removed("a", old: 1), .added("b", new: 1)],
            [.removed("c", old: 9), .added("d", new: 9)],
        ])
    }

    @Test func skipsTheNoteAboutAMissingFinalNewline() {
        let patch = "@@ -1 +1 @@\n-a\n\\ No newline at end of file\n+b\n\\ No newline at end of file"

        #expect(UnifiedPatch.hunks(in: patch)?.first?.lines == [.removed("a", old: 1), .added("b", new: 1)])
    }

    /// Swift treats "\r\n" as one character, which would hide every line break in the file.
    @Test func keepsWindowsLineEndings() {
        let patch = "@@ -1,2 +1,2 @@\n a\r\n-b\r\n+c\r"

        #expect(UnifiedPatch.hunks(in: patch)?.first?.lines == [
            .unchanged("a\r", old: 1, new: 1), .removed("b\r", old: 2), .added("c\r", new: 2),
        ])
    }

    /// Code that itself looks like a diff must not be read as one.
    @Test func trustsTheCountsOverTheText() {
        let hunks = UnifiedPatch.hunks(in: "@@ -0,0 +1,2 @@\n+@@ -1 +1 @@\n+-a")

        #expect(hunks?.first?.lines == [.added("@@ -1 +1 @@", new: 1), .added("-a", new: 2)])
    }

    @Test func readsAnyCharacterAndAnyNote() {
        let hunks = UnifiedPatch.hunks(in: "@@ -1 +1,2 @@ \u{2003}función é\r\n-👩‍👩‍👧\n+\u{301}e\n+")

        #expect(hunks?.first?.context == "función é\r")
        #expect(hunks?.first?.lines == [.removed("👩‍👩‍👧", old: 1), .added("\u{301}e", new: 1), .added("", new: 2)])
    }

    @Test(arguments: [
        "", "\n", "not a patch", "@@ -1,2 +1,2 @@\n a", "@@ -1 +1 @@\n-a\n+b\nstray", "@@ -1 +1 @@\n-a\n+b\n",
        "@@ -1 +1 @@\n\n-a\n+b", "@@ -1, +1 @@\n-a\n+b", "@@ -a +1 @@\n-a\n+b", "@@ -1 +1\n-a\n+b", "@@ -1,1 +1,2 @@\n-a\n+b\n-c",
        "@@ -9223372036854775807,9 +1 @@\n-a\n+b", "@@ -99999999999999999999 +1 @@\n-a\n+b",
    ])
    func rejectsAPatchThatDoesNotAddUp(_ patch: String) {
        #expect(UnifiedPatch.hunks(in: patch) == nil)
    }
}
