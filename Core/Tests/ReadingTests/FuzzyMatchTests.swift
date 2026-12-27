import Reading
import Testing

struct FuzzyMatchTests {
    @Test(arguments: [
        ("rsw", "ReviewSidebarWidth", true),
        ("RSW", "reviewsidebarwidth", true),
        ("éc", "École", true),
        ("", "anything", true),
        ("  ", "anything", true),
        ("wrs", "ReviewSidebarWidth", false),
        ("aa", "a", false),
        ("a", "", false),
    ])
    func findsLettersInOrder(pattern: String, text: String, isFound: Bool) {
        #expect((FuzzyPattern(pattern).match(in: FuzzyText(text)) != nil) == isFound)
    }

    @Test(arguments: [
        // A word in the name rather than the end of a folder.
        ("test", "latest/test.ts", [7, 8, 9, 10]),
        // Starts of words and humps rather than the first letters that fit.
        ("rv", "Reading/ReviewView.swift", [8, 14]),
        ("hs", "HTTPServer", [0, 4]),
        ("fb", "football-fun-ball", [9, 13]),
        // Words in any order.
        ("user api", "src/api/user.ts", [4, 5, 6, 8, 9, 10, 11]),
        ("api/us", "src/api/user.ts", [4, 5, 6, 7, 8, 9]),
    ])
    func picksTheMostTellingLetters(pattern: String, path: String, offsets: [Int]) throws {
        let match = try #require(FuzzyPattern(pattern).match(in: FuzzyText(path: path)))
        #expect(match.offsets.sorted() == offsets)
    }

    @Test(arguments: [
        ("palette", ["palette/index.ts", "src/theme/Palette.swift"], "src/theme/Palette.swift"),
        ("index", ["web/index.test.ts", "web/index.ts"], "web/index.ts"),
        ("user", ["src/superuser.ts", "src/user.ts"], "src/user.ts"),
        ("rv", ["Reading/Drive.swift", "Reading/ReviewView.swift"], "Reading/ReviewView.swift"),
        ("fmt", ["src/formatter.ts", "src/fmt.ts"], "src/fmt.ts"),
        ("index", ["a/very/deep/folder/index.ts", "src/index.ts"], "src/index.ts"),
    ])
    func ranksTheLikelyFileFirst(pattern: String, paths: [String], best: String) {
        #expect(FuzzyPattern(pattern).ranked(paths, by: FuzzyText.init(path:)).first?.item == best)
    }

    @Test func leavesOutWhatDoesNotMatchAndKeepsTheOrderOfEquals() {
        let ranked = FuzzyPattern("next").ranked(["Next file", "Bottom", "Next pane"], by: { FuzzyText($0) })
        #expect(ranked.map(\.item) == ["Next file", "Next pane"])
    }

    @Test func staysFastInALargePullRequest() {
        let texts = (0..<500).map { FuzzyText(path: "packages/application-\($0)/src/components/settings/SettingsPanel\($0).tsx") }
        let time = ContinuousClock().measure { _ = FuzzyPattern("settings panel tsx").ranked(texts, by: \.self) }
        #expect(time < .milliseconds(500))
    }
}
