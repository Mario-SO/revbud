import Appearance
import Fixtures
import Highlighting
import PullRequests
import Testing

struct HighlightJSTests {
    private let highlighter = HighlightJS()

    @Test func readsSwift() async {
        let roles = await roles(in: #"@MainActor func go(_ a: String) -> Bool { a == "x" } // yes"#, of: "Go.swift")

        #expect(roles.contains(Piece("@MainActor", .macro)))
        #expect(roles.contains(Piece("func", .keyword)))
        #expect(roles.contains(Piece("go", .function)))
        #expect(roles.contains(Piece("String", .type)))
        #expect(roles.contains(Piece("==", .operator)))
        #expect(roles.contains(Piece(#""x""#, .string)))
        #expect(roles.contains(Piece("// yes", .comment)))
    }

    @Test func readsTypeScriptWithMarkup() async {
        let roles = await roles(in: #"const A = () => <Row title="x" onClick={go}>{MAX_ROWS}</Row>"#, of: "Row.tsx")

        #expect(roles.contains(Piece("const", .keyword)))
        #expect(roles.contains(Piece("Row", .tag)))
        #expect(roles.contains(Piece("title", .attribute)))
        #expect(roles.contains(Piece(#""x""#, .string)))
        #expect(!roles.contains { $0.text.contains("go") }, "Code in braces is not a string")
    }

    @Test func knowsALanguageByItsName() async {
        #expect(await roles(in: "const a = 1", of: "code.typescript").contains(Piece("const", .keyword)))
    }

    @Test func readsPython() async {
        let roles = await roles(in: #"def go(n: int = 1): return f"a {n} b" if n else None"#, of: "go.py")

        #expect(roles.contains(Piece("def", .keyword)))
        #expect(roles.contains(Piece("go", .function)))
        #expect(roles.contains(Piece("int", .type)))
        #expect(roles.contains(Piece("1", .number)))
        #expect(roles.contains(Piece("None", .constant)))
        #expect(roles.contains(Piece(#"f"a "#, .string)))
        #expect(!roles.contains { $0.text.contains("{n}") }, "A value put into a string is not text")
    }

    @Test func readsJSON() async {
        #expect(await roles(in: #"{"a": [1, true, "x"]}"#, of: "a.json") == [
            Piece("{", .punctuation), Piece(#""a""#, .property), Piece(":", .punctuation),
            Piece("[", .punctuation), Piece("1", .number), Piece(",", .punctuation),
            Piece("true", .constant), Piece(",", .punctuation), Piece(#""x""#, .string),
            Piece("]}", .punctuation),
        ])
    }

    /// One line in a language that highlight.js keeps in a file of its own, or that is known by
    /// something other than a plain extension.
    @Test(arguments: [
        ("Dockerfile", "FROM swift:6", "FROM", SyntaxRole.keyword),
        ("deploy/Dockerfile.dev", "RUN echo hi", "echo", .function),
        ("api.proto", "message Job { string id = 1; }", "Job", .type),
        ("lib/a.ex", "def go(x), do: x", "go", .function),
        ("build.gradle", "id 'java' // yes", "// yes", .comment),
        ("build.gradle.kts", "val a = 1", "val", .keyword),
        ("Makefile", "all: build", "all: build", .function),
        ("Gemfile", "gem 'rails'", "'rails'", .string),
        (".env.local", "A=1 # yes", "# yes", .comment),
        ("ci.yml", "a: 1", "a:", .property),
        ("App.vue", "<div>", "div", .tag),
        ("View.mm", "@interface A : B", "A", .type),
        ("Job.cs", "class Job { void Go() {} }", "Job", .type),
        ("Job.cs", "class Job { void Go() {} }", "Go", .function),
        ("main.tf", #"name = "relay""#, "name", .property),
    ])
    func knowsTheLanguage(path: String, line: String, text: String, role: SyntaxRole) async {
        #expect(await roles(in: line, of: path).contains(Piece(text, role)))
    }

    @Test(arguments: ["notes.unknown", "LICENSE", "a.txt", ".gitignore"])
    func leavesAnUnknownLanguagePlain(path: String) async {
        let file = ChangedFile.fixture(path, patch: "@@ -0,0 +1 @@\n+let a = 1")

        #expect(await highlighter.highlight(file) == .none)
    }

    @Test func carriesACommentAndAStringOverLines() async {
        let file = ChangedFile.fixture("a.ts", patch: """
            @@ -0,0 +1,6 @@
            +/* one
            +
            +   two */ let a = `x
            +  y ${a} z
            +`
            +a
            """)
        let highlights = await highlighter.highlight(file)

        #expect(highlights[.new(1)] == [.init(0..<6, .comment)])
        #expect(highlights[.new(2)].isEmpty)
        #expect(highlights[.new(3)] == [.init(0..<9, .comment), .init(10..<13, .keyword), .init(18..<20, .string)])
        #expect(highlights[.new(4)] == [.init(0..<4, .string), .init(8..<10, .string)])
        #expect(highlights[.new(5)] == [.init(0..<1, .string)])
        #expect(highlights[.new(6)].isEmpty)
    }

    @Test func countsInUTF16FromTheStartOfTheLine() async {
        let file = ChangedFile.fixture("a.ts", patch: "@@ -0,0 +1,2 @@\n+// 👩‍👩‍👧 é\n+\tf(\"🎉\", 1)")
        let highlights = await highlighter.highlight(file)

        #expect(highlights[.new(1)] == [.init(0..<13, .comment)])
        #expect(highlights[.new(2)].contains(.init(3..<7, .string)))
        #expect(highlights[.new(2)].contains(.init(9..<10, .number)))
    }

    /// The comment only opens in the old version, so only there is the next line part of it.
    @Test func readsEachSideOnItsOwn() async {
        let file = ChangedFile.fixture("a.ts", patch: """
            @@ -1,3 +1,3 @@
            -/* off
            -let a = 1 */
            +let a = 1
            +// on
             let b = 2
            """)
        let highlights = await highlighter.highlight(file)

        #expect(highlights[.old(2)] == [.init(0..<12, .comment)])
        #expect(highlights[.new(1)].first == .init(0..<3, .keyword))
        #expect(highlights[.new(2)] == [.init(0..<5, .comment)])
        #expect(highlights[.new(3)].first == .init(0..<3, .keyword))
    }

    @Test func leavesAnEndlessLinePlainAndReadsTheRest() async {
        let endless = "let a = \"" + String(repeating: "x", count: 6_000)
        let file = ChangedFile.fixture("a.ts", patch: "@@ -0,0 +1,2 @@\n+\(endless)\n+let b = 1")
        let highlights = await highlighter.highlight(file)

        #expect(highlights[.new(1)].isEmpty)
        #expect(highlights[.new(2)].first == .init(0..<3, .keyword))
    }

    @Test func leavesAnEnormousFilePlain() async {
        let lines = String(repeating: "\n+let a = 1", count: 10_001)

        #expect(await highlighter.highlight(.fixture("a.ts", patch: "@@ -0,0 +1,10001 @@" + lines)) == .none)
    }

    @Test func stopsWhenNobodyIsWaiting() async {
        let file = PullRequest.fixture().files[0]
        let highlighter = highlighter

        let abandoned = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await highlighter.highlight(file)
        }

        #expect(await abandoned.value == .none)
        #expect(await highlighter.highlight(file) != .none, "The empty answer must not be kept")
    }

    /// It has room for two of these three, and none for the last.
    @Test func answersTheSameAfterForgetting() async {
        let small = HighlightJS(remembering: 5)
        let files = ["a.ts", "b.py", "c.swift"].map { ChangedFile.fixture($0, patch: "@@ -0,0 +1,2 @@\n+let a = 1\n+\"x\"") }
            + [.fixture("d.ts", patch: "@@ -0,0 +1,6 @@" + String(repeating: "\n+let a = 1", count: 6))]

        for file in files + files.reversed() + files {
            let expected = await highlighter.highlight(file)
            #expect(expected != .none)
            #expect(await small.highlight(file) == expected)
        }
    }

    @Test func keepsSpansInOrderAndApart() async {
        let file = ChangedFile.fixture("a.tsx", patch: """
            @@ -0,0 +1,5 @@
            +/** @param {string} a */
            +@Component({ a: `x ${b + `y ${"z"}`}` })
            +export class A<T> extends B { private x: number = /a[b]\\/c/g.exec("\\n") ?? null }
            +const c = css`a { color: ${red}; }`, d = <p a="b" {...c}>&amp; {`e`}</p>;
            +const { f, ...g } = await import("h")
            """)
        let highlights = await highlighter.highlight(file)

        for line in file.hunks.flatMap(\.lines) {
            let spans = highlights[line.id]
            var end = 0

            #expect(!spans.isEmpty)
            for span in spans {
                #expect(span.range.lowerBound >= end && !span.range.isEmpty)
                end = span.range.upperBound
            }
            #expect(end <= line.text.utf16.count)
        }
    }

    private struct Piece: Hashable {
        let text: String
        let role: SyntaxRole

        init(_ text: String, _ role: SyntaxRole) {
            self.text = text
            self.role = role
        }
    }

    /// The text and role of everything found in a file with one line.
    private func roles(in line: String, of path: String) async -> [Piece] {
        let highlights = await highlighter.highlight(.fixture(path, patch: "@@ -0,0 +1 @@\n+" + line))
        let units = Array(line.utf16)

        return highlights[.new(1)].map { Piece(String(decoding: units[$0.range], as: UTF16.self), $0.role) }
    }
}
