import PullRequests
import Testing

struct UnifiedDiffTests {
    @Test func tellsWhatHappenedToEachFile() throws {
        let files = try #require(UnifiedDiff.files(in: """
            diff --git a/src/edited.rs b/src/edited.rs
            index 7898192..6178079 100644
            --- a/src/edited.rs
            +++ b/src/edited.rs
            @@ -1 +1,2 @@ fn main
            -a
            +b
            +c
            diff --git a/new.rs b/new.rs
            new file mode 100644
            index 0000000..6178079
            --- /dev/null
            +++ b/new.rs
            @@ -0,0 +1 @@
            +b
            diff --git a/old.rs b/old.rs
            deleted file mode 100644
            index 7898192..0000000
            --- a/old.rs
            +++ /dev/null
            @@ -1 +0,0 @@
            -a
            diff --git a/before.rs b/after.rs
            similarity index 90%
            rename from before.rs
            rename to after.rs
            index 7898192..6178079 100644
            --- a/before.rs
            +++ b/after.rs
            @@ -1 +1 @@
            -a
            +b

            """))

        #expect(files.map(\.path) == ["src/edited.rs", "new.rs", "old.rs", "after.rs"])
        #expect(files.map(\.change) == [.modified, .added, .removed, .renamed])
        #expect(files.map(\.previousPath) == [nil, nil, nil, "before.rs"])
        #expect(files.map(\.additions) == [2, 1, 0, 1])
        #expect(files.map(\.deletions) == [1, 0, 1, 1])
        #expect(files[0].hunks.first?.context == "fn main")
    }

    @Test func namesFilesThatHaveNoLinesToShow() throws {
        let files = try #require(UnifiedDiff.files(in: """
            diff --git a/my icon.png b/my icon.png
            index 7898192..6178079 100644
            Binary files a/my icon.png and b/my icon.png differ
            diff --git a/run.sh b/run.sh
            old mode 100644
            new mode 100755
            diff --git a/here.txt b/there/here.txt
            similarity index 100%
            rename from here.txt
            rename to there/here.txt
            """))

        #expect(files.map(\.path) == ["my icon.png", "run.sh", "there/here.txt"])
        #expect(files.allSatisfy { $0.content == .unavailable })
    }

    /// Git marks the end of a name with spaces in it, and removed SQL comments look like headers.
    @Test func isNotFooledByNamesOrCode() {
        let files = UnifiedDiff.files(in: """
            diff --git a/a b.sql b/a b.sql
            index 7898192..6178079 100644
            --- a/a b.sql\t
            +++ b/a b.sql\t
            @@ -1 +1 @@
            --- a/note
            +++ b/note
            """)

        #expect(files?.map(\.path) == ["a b.sql"])
        #expect(files?.first?.hunks.first?.lines == [.removed("-- a/note", old: 1), .added("++ b/note", new: 1)])
    }

    @Test func readsWindowsLineEndingsAndNoFilesAtAll() {
        let files = UnifiedDiff.files(in: "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-a\r\n+b\r\n")

        #expect(files?.first?.hunks.first?.lines == [.removed("a\r", old: 1), .added("b\r", new: 1)])
        #expect(UnifiedDiff.files(in: "") == [])
    }

    @Test(arguments: [
        "\n",
        "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-a\n+b\n\n",
        "<html>",
        "diff --git a/a.txt b/a.txt\nsomething new\n@@ -1 +1 @@\n-a\n+b",
        "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1,2 +1 @@\n-a\n+b",
        #"diff --git "a/caf\303\251.txt" "b/caf\303\251.txt""#,
    ])
    func givesUpOnWhatItDoesNotUnderstand(_ diff: String) {
        #expect(UnifiedDiff.files(in: diff) == nil)
    }
}
