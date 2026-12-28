@testable import DesignSystem
import CoreGraphics
import Testing

@MainActor
struct LineMapTests {
    private let lines = LineMap()
    private let first = LineMap.Place(path: "a.swift", position: .new(1))
    private let second = LineMap.Place(path: "a.swift", position: .new(2))

    init() {
        for (index, place) in [first, second].enumerated() {
            lines.set(CGRect(x: 0, y: index * 20, width: 100, height: 20), for: place)
            lines.appear(place)
        }
    }

    @Test func findsTheLineAtAHeight() {
        #expect(lines.place(at: 5) == first)
        #expect(lines.place(at: 25) == second)
        #expect(lines.place(at: 400) == second)
        #expect(lines.place(under: 20) == second)
    }

    @Test func findsALineThatScrolledAwayAndCameBackToTheSamePlace() {
        lines.disappear(first)
        #expect(lines.place(at: 5) == second)
        #expect(lines.frame(of: first) == nil)

        lines.appear(first)
        #expect(lines.place(at: 5) == first)
    }

    @Test func knowsEveryRowThatIsDrawn() {
        let note = DiffPlace(path: "a.swift", row: .draft)
        lines.set(CGRect(x: 0, y: 40, width: 100, height: 60), for: note)
        lines.disappear(first)
        #expect(Set(lines.rows.keys) == [DiffPlace(path: "a.swift", row: .line(.new(2))), note])

        lines.set(nil, for: note)
        #expect(lines.rows[note] == nil)
    }

    @Test func tellsTheSidesOfASplitDiffApart() {
        let beside = LineMap.Place(path: "a.swift", position: .old(1))
        lines.set(CGRect(x: 101, y: 0, width: 100, height: 20), for: beside)
        lines.appear(beside)

        #expect(lines.place(at: 5, x: 50) == first)
        #expect(lines.place(at: 5, x: 150) == beside)
        #expect(lines.place(at: 5, x: 500) == nil)
    }

    @Test func staysInOneFileWhenAsked() {
        let other = LineMap.Place(path: "b.swift", position: .new(1))
        lines.set(CGRect(x: 0, y: 40, width: 100, height: 20), for: other)
        lines.appear(other)

        #expect(lines.place(at: 45) == other)
        #expect(lines.place(at: 45, in: "a.swift") == second)
        #expect(lines.place(under: 60) == nil)
    }

    @Test func takesLinesFromADiffThatKnowsWhereTheyAre() {
        let other = LineMap.Place(path: "b.swift", position: .new(9))
        lines.show([other: CGRect(x: 0, y: 100, width: 100, height: 20)])

        #expect(lines.place(at: 5) == other)
        #expect(lines.frame(of: first) == nil)
    }
}
