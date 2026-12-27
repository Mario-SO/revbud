import PullRequests
import Testing

struct LinePairTests {
    @Test func putsRemovedLinesBesideTheirReplacement() throws {
        let patch = "@@ -1,5 +1,4 @@\n a\n-b\n-c\n-d\n+B\n+C\n e"
        let pairs = try #require(UnifiedPatch.hunks(in: patch)?.first).pairs

        #expect(pairs.map(\.old?.text) == ["a", "b", "c", "d", "e"])
        #expect(pairs.map(\.new?.text) == ["a", "B", "C", nil, "e"])
    }

    @Test func leavesTheOldSideEmptyWhereThereIsMoreNow() throws {
        let patch = "@@ -1,2 +1,3 @@\n-a\n+A\n+B\n-c\n+C"
        let pairs = try #require(UnifiedPatch.hunks(in: patch)?.first).pairs

        #expect(pairs.map(\.old?.text) == ["a", nil, "c"])
        #expect(pairs.map(\.new?.text) == ["A", "B", "C"])
    }
}
