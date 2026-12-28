import CoreGraphics
@testable import DesignSystem
import Testing

struct DiffHeightsTests {
    /// Two files of ten lines, 20 points each, under headers of 30.
    private let heights = DiffHeights(["a", "b"].map { ($0, DiffHeightsTests.file()) })

    private static func file() -> FileHeights {
        FileHeights(header: 30, rows: (1...10).map { (.line(.new($0)), 20) })
    }

    @Test func addsUpEveryFile() {
        #expect(heights.total == 460)
        #expect(heights.span(of: line(1, in: "b")) == 260...280)
        #expect(heights.span(of: line(11, in: "b")) == nil)
    }

    @Test func knowsHowTallAFoldedFileIs() {
        let heights = DiffHeights([("a", FileHeights(header: 0, rows: [(nil, 30)])), ("b", Self.file())], bottom: 20)
        #expect(heights.span(of: DiffPlace(path: "a", row: nil)) == 0...30)
        #expect(heights.total == 280)
    }

    private func line(_ number: Int, in path: String) -> DiffPlace { DiffPlace(path: path, row: .line(.new(number))) }
}

struct WrappingTests {
    @Test(arguments: [
        ("", 1), ("0123456789", 1), ("0123456789a", 2), ("one two three", 2),
        // A word that doesn't fit goes to the next line as a whole.
        ("aaaaaa bbbbbb cccccc", 3),
        ("12345 7890     ", 1),
        ("\r", 1), ("one\ntwo", 2),
    ])
    func countsLinesOfTenCharacters(text: String, lines: Int) {
        #expect(Wrapping.lineCount(of: text, columns: 10) == lines)
    }

    @Test func givesWideCharactersMoreRoom() {
        #expect(Wrapping.lineCount(of: "日本語のテ", columns: 10) == 1)
        #expect(Wrapping.lineCount(of: "日本語のテキスト", columns: 10) == 2)
    }
}
