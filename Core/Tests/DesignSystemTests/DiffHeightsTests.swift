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

    @Test(arguments: [0, 30, 145, 230, 360]) func saysHowFarSomeoneScrolled(top: CGFloat) throws {
        let progress = try #require(heights.progress(of: top...(top + 100), drawn: drawn(movedBy: 0)))
        #expect(abs(progress - top / 360) < 0.0001)
    }

    /// The stack may think that a row is somewhere else than it is. Only the row counts.
    @Test func goesByRowsAndNotByWhereTheStackPutsThem() throws {
        let progress = try #require(heights.progress(of: 5100...5200, drawn: drawn(movedBy: 5000)))
        #expect(abs(progress - 100 / 360) < 0.0001)
    }

    @Test func reachesBothEndsEvenIfARowIsTallerThanThought() {
        var drawn = drawn(movedBy: 0)
        drawn[line(10, in: "b")] = CGRect(x: 0, y: 440, width: 100, height: 60)
        #expect(heights.progress(of: 0...100, drawn: drawn) == 0)
        #expect(heights.progress(of: 400...500, drawn: drawn) == 1)
    }

    @Test func neverGoesBackWhileScrollingPastSuchARow() {
        let heights = DiffHeights([("a", Self.file())])
        // The first line takes up 300 points instead of 20.
        let drawn = Dictionary(uniqueKeysWithValues: (1...10).map { number in
            (line(number, in: "a"), CGRect(x: 0, y: number == 1 ? 30 : 290 + number * 20, width: 100, height: number == 1 ? 300 : 20))
        })
        let steps = stride(from: 0.0, through: 410, by: 5).compactMap { heights.progress(of: $0...($0 + 100), drawn: drawn) }
        #expect(steps.count == 83)
        #expect(steps == steps.sorted())
    }

    @Test func saysNothingWhereThereIsNothingToScroll() {
        #expect(heights.progress(of: 0...460, drawn: drawn(movedBy: 0)) == nil)
        #expect(heights.progress(of: 0...100, drawn: [:]) == nil)
        #expect(DiffHeights().spot(at: 0.5) == nil)
    }

    @Test func findsTheRowAtAPlace() throws {
        let spot = try #require(heights.spot(at: 265 / 460))
        #expect(spot.place == line(1, in: "b"))
        #expect(abs(spot.distance - 5) < 0.0001)
        #expect(spot.rowHeight == 20)

        // Over the first row is the header.
        let header = try #require(heights.spot(at: 240 / 460))
        #expect(header.place == line(1, in: "b"))
        #expect(abs(header.distance + 20) < 0.0001)
        #expect(heights.spot(at: 1)?.place == line(10, in: "b"))
    }

    @Test func findsAFoldedFile() {
        let heights = DiffHeights([("a", FileHeights(header: 0, rows: [(nil, 30)])), ("b", Self.file())])
        #expect(heights.spot(at: 10 / 260)?.place == DiffPlace(path: "a", row: nil))
    }

    private func line(_ number: Int, in path: String) -> DiffPlace { DiffPlace(path: path, row: .line(.new(number))) }

    private func drawn(movedBy distance: CGFloat) -> [DiffPlace: CGRect] {
        var drawn: [DiffPlace: CGRect] = [:]
        for (path, top) in [("a", 30.0), ("b", 260)] {
            for number in 1...10 {
                drawn[line(number, in: path)] = CGRect(x: 0, y: distance + top + Double(number - 1) * 20, width: 100, height: 20)
            }
        }
        return drawn
    }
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

    @Test func goesOnUnderItsOwnStart() {
        #expect(Wrapping.lineCount(of: "   1234567", columns: 10, indentShare: 0.4) == 1)
        #expect(Wrapping.lineCount(of: "   1234567 1234567", columns: 10, indentShare: 0.4) == 2)
        // A deep indent gives way to the code.
        #expect(Wrapping.lineCount(of: "        123456", columns: 10, indentShare: 0.4) == 1)
        #expect(Wrapping.lineCount(of: "\t123456 1", columns: 10, tabWidth: 4, indentShare: 0.4) == 2)
    }

    @Test func givesWideCharactersMoreRoom() {
        #expect(Wrapping.lineCount(of: "日本語のテ", columns: 10) == 1)
        #expect(Wrapping.lineCount(of: "日本語のテキスト", columns: 10) == 2)
    }
}
