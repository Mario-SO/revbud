import Appearance
@testable import DesignSystem
import Testing

struct CodeTextTests {
    @Test func cutsOnlyWhereTheLookChanges() {
        #expect(pieces("let a = 1", spans: [.init(0..<3, .keyword), .init(8..<9, .number)]) == [
            piece("let", .keyword), piece(" a = "), piece("1", .number),
        ])
    }

    @Test func marksPartOfASpan() {
        #expect(pieces("\"one two\"", spans: [.init(0..<9, .string)], changes: [5..<8]) == [
            piece("\"one ", .string), piece("two", .string, .change), piece("\"", .string),
        ])
    }

    @Test func drawsAMatchOverAChange() {
        #expect(pieces("abcdef", changes: [0..<4], matches: [2..<6]) == [
            piece("ab", nil, .change), piece("cd", nil, .match), piece("ef", nil, .match),
        ])
    }

    @Test func returnsToTheChangeAfterAMatch() {
        #expect(pieces("abcdef", changes: [0..<6], matches: [2..<3, 3..<4]) == [
            piece("ab", nil, .change), piece("c", nil, .match), piece("d", nil, .match), piece("ef", nil, .change),
        ])
    }

    @Test func runsTabsToTheNextStop() {
        #expect(pieces("\ta\tb", tabWidth: 4).map(\.text) == ["    a   b"])
        #expect(pieces("\ta\tb", tabWidth: 2).map(\.text) == ["  a b"])
    }

    /// Ranges count the tab as one unit, however wide it is drawn.
    @Test func keepsRangesInPlaceAroundTabs() {
        #expect(pieces("\ta\tbc", spans: [.init(1..<2, .type)], changes: [2..<4], tabWidth: 4) == [
            piece("    "), piece("a", .type), piece("   b", nil, .change), piece("c"),
        ])
    }

    @Test func countsInUTF16() {
        #expect(pieces("🎉 é x", matches: [5..<6]) == [piece("🎉 é "), piece("x", nil, .match)])
    }

    @Test func leavesOutAWindowsLineEnding() {
        #expect(pieces("a\r", changes: [1..<2]) == [piece("a")])
        #expect(pieces("\r").isEmpty)
    }

    @Test func ignoresWhatLiesPastTheEnd() {
        #expect(pieces("ab", spans: [.init(1..<9, .type)], matches: [7..<8]) == [piece("a"), piece("b", .type)])
        #expect(pieces("", matches: [0..<1]).isEmpty)
    }

    private func pieces(
        _ line: String,
        spans: [SyntaxHighlights.Span] = [],
        changes: [Range<Int>] = [],
        matches: [Range<Int>] = [],
        tabWidth: Int = 4
    ) -> [CodePiece] {
        CodePiece.pieces(of: line, spans: spans, changes: changes, matches: matches, tabWidth: tabWidth)
    }

    private func piece(_ text: String, _ role: SyntaxRole? = nil, _ mark: CodePiece.Mark? = nil) -> CodePiece {
        CodePiece(text: text, role: role, mark: mark)
    }
}
