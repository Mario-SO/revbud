import PullRequests
import Reviews
import Testing

struct StatementTests {
    private let file = SamplePullRequest.pullRequest.files[0]

    private func numbers(_ passage: Passage?) -> [Int]? { passage?.lines.compactMap { $0.newNumber ?? $0.oldNumber } }

    @Test func aBlockIsTakenWhole() {
        #expect(numbers(Passage(statementAt: .new(9), in: file)) == [9, 10, 11, 12, 13])
    }

    @Test func aLineInsideABlockTakesItsNeighbours() {
        #expect(numbers(Passage(statementAt: .new(11), in: file)) == [10, 11, 12])
    }

    @Test func removedLinesStayAmongThemselves() {
        #expect(numbers(Passage(statementAt: .old(8), in: file)) == [8, 9])
    }

    @Test func anUntouchedLineIsAlone() {
        #expect(numbers(Passage(statementAt: .new(8), in: file)) == [8])
        #expect(Passage(statementAt: .new(99), in: file) == nil)
    }

    @Test func aFunctionThatWasNotChangedGoesToItsEnd() {
        // The removed lines are between its start and its end.
        #expect(Passage(statementAt: .new(7), in: file)?.lines.last?.text == "}")
    }

    @Test func aChangeGoesUpToUntouchedLines() {
        #expect(numbers(Passage(changeAt: .new(10), in: file)) == [8, 9, 9, 10, 11, 12, 13])
        #expect(Passage(changeAt: .new(8), in: file) == nil)
    }
}
