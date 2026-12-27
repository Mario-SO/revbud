import Reading
import Testing

struct GlobPatternTests {
    @Test(arguments: [
        ("*.snap", "src/__snapshots__/a.snap"),
        ("*.snap", "a.snap"),
        ("docs/", "docs/a/b.md"),
        ("docs/", "packages/docs/b.md"),
        ("docs", "docs/b.md"),
        ("docs", "src/docs"),
        ("/docs/", "docs/b.md"),
        ("src/api", "src/api/v2/a.ts"),
        ("src/*/a.ts", "src/api/a.ts"),
        ("src/**/fixtures", "src/fixtures/a.json"),
        ("src/**/fixtures", "src/a/b/fixtures/a.json"),
        ("**/fixtures/", "a/fixtures/b"),
        ("src/**", "src/a/b.ts"),
        ("?.ts", "src/é.ts"),
        ("*a*b*", "xaxbx"),
        ("app/[slug]/", "app/[slug]/page.tsx"),
        ("  *.snap ", "a.snap"),
    ])
    func matches(pattern: String, path: String) throws {
        #expect(try GlobPattern(pattern).matches(path))
    }

    @Test(arguments: [
        ("*.snap", "a.snapshot"),
        ("docs/", "src/docs"),
        ("/docs/", "packages/docs/b.md"),
        ("src/api", "lib/src/api/a.ts"),
        ("src/*/a.ts", "src/a.ts"),
        ("src/*", "lib/a.ts"),
        ("src/**", "src"),
        ("?.ts", "ab.ts"),
        ("*.TS", "a.ts"),
    ])
    func leavesTheRest(pattern: String, path: String) throws {
        #expect(try !GlobPattern(pattern).matches(path))
    }

    @Test(arguments: [
        ("", GlobPattern.Problem.empty), ("  ", .empty), ("/", .empty),
        ("*", .hidesEverything), ("**/*", .hidesEverything),
        ("!a.ts", .bringsBack),
    ])
    func refusesWhatSaysNothing(pattern: String, problem: GlobPattern.Problem) {
        #expect(throws: problem) { try GlobPattern(pattern) }
    }

    @Test(.timeLimit(.minutes(1))) func staysFastWithManyStars() throws {
        #expect(try !GlobPattern("*a*a*a*a*a*a*a*a*b").matches(String(repeating: "a", count: 2000)))
    }
}
