import Foundation
import Reading
import Testing

struct PaneLayoutTests {
    private let bounds = CGRect(x: 0, y: 0, width: 300, height: 200)

    @Test func splittingTheSameWayMakesEquals() {
        var layout = PaneLayout()
        let second = layout.split(0, towards: .right)
        let third = layout.split(second, towards: .right)

        #expect(layout.panes == [0, second, third])
        #expect(layout.frames(in: bounds).values.allSatisfy { abs($0.width - 100) < 0.001 })
    }

    @Test func splittingTheOtherWayDividesOnePane() throws {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        let below = layout.split(right, towards: .down)
        let frames = layout.frames(in: bounds, gap: 10)

        #expect(frames[0] == CGRect(x: 0, y: 0, width: 145, height: 200))
        #expect(frames[right] == CGRect(x: 155, y: 0, width: 145, height: 95))
        #expect(frames[below] == CGRect(x: 155, y: 105, width: 145, height: 95))
        #expect(layout.dividers(in: bounds, gap: 10).count == 2)
    }

    @Test func splittingToTheLeftOrUpPutsTheNewPaneFirst() {
        var layout = PaneLayout()
        let left = layout.split(0, towards: .left)
        let above = layout.split(left, towards: .up)
        #expect(layout.panes == [above, left, 0])
    }

    @Test func closingGivesTheRoomBack() {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        let below = layout.split(right, towards: .down)

        layout.close(right)
        #expect(layout.frames(in: bounds)[below] == CGRect(x: 150, y: 0, width: 150, height: 200))
        layout.close(0)
        #expect(layout.frames(in: bounds) == [below: bounds])
        layout.close(below)
        #expect(layout.panes == [below])
    }

    @Test func findsTheNeighbourThatSharesTheMost() {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        let below = layout.split(right, towards: .down)
        layout.place(layout.dividers(in: bounds).first { $0.axis == .vertical }!, at: 0.3)

        #expect(layout.neighbour(of: 0, towards: .right) == below)
        #expect(layout.neighbour(of: below, towards: .up) == right)
        #expect(layout.neighbour(of: right, towards: .left) == 0)
        #expect(layout.neighbour(of: 0, towards: .left) == nil)
    }

    @Test func aDividerStopsBeforeAPaneIsGone() {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        let divider = layout.dividers(in: bounds, smallest: CGSize(width: 30, height: 30))[0]

        layout.place(divider, at: 0.52, snapping: 0.03)
        #expect(layout.dividers(in: bounds)[0].share == 0.5)
        layout.place(divider, at: -5)
        #expect(abs(layout.frames(in: bounds)[0]!.width - 30) < 0.001)
        layout.makeEqual()
        #expect(layout.frames(in: bounds)[right]?.width == 150)
    }

    @Test func noPaneIsTooSmallWhileThereIsRoom() {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        layout.place(layout.dividers(in: bounds)[0], at: 0.8)
        let below = layout.split(right, towards: .down)
        let smallest = CGSize(width: 80, height: 40)

        #expect(layout.frames(in: bounds)[below]!.width < 61)
        #expect(abs(layout.frames(in: bounds, smallest: smallest)[below]!.width - 80) < 0.001)
        #expect(abs(layout.frames(in: bounds, smallest: smallest)[0]!.width - 220) < 0.001)

        // A window too small for everyone is still shared by what each needs.
        let tiny = layout.frames(in: CGRect(x: 0, y: 0, width: 100, height: 100), smallest: smallest)
        #expect(abs(tiny[0]!.width - 50) < 0.001 && abs(tiny[below]!.width - 50) < 0.001)
    }

    @Test func aDividerStartsFromWhatIsShown() {
        var layout = PaneLayout()
        let right = layout.split(0, towards: .right)
        layout.place(layout.dividers(in: bounds)[0], at: 0.9)
        let divider = layout.dividers(in: bounds, smallest: CGSize(width: 60, height: 60))[0]

        #expect(abs(divider.share - 0.8) < 0.001)
        layout.place(divider, at: divider.share)
        #expect(abs(layout.frames(in: bounds)[right]!.width - 60) < 0.001)
    }

    @Test func movesAPaneBesideAnother() {
        var layout = PaneLayout()
        let second = layout.split(0, towards: .right)
        layout.move(0, beside: second, towards: .down)
        #expect(layout.frames(in: bounds)[0] == CGRect(x: 0, y: 100, width: 300, height: 100))
    }

    @Test func givesAPaneAWholeSide() {
        var layout = PaneLayout()
        let second = layout.split(0, towards: .right)
        let third = layout.split(second, towards: .right)

        layout.move(0, along: .down)
        #expect(layout.frames(in: bounds)[0] == CGRect(x: 0, y: 100, width: 300, height: 100))
        layout.move(0, along: .left)
        #expect(layout.panes == [0, second, third])
        layout.split(along: .right)
        #expect(layout.panes.count == 4)
    }

    @Test func swapsPlacesAndKeepsTheRoom() {
        var layout = PaneLayout()
        let second = layout.split(0, towards: .right)
        layout.place(layout.dividers(in: bounds)[0], at: 0.25)
        layout.swap(0, with: second)

        #expect(layout.panes == [second, 0])
        #expect(layout.frames(in: bounds)[second]?.width == 75)
    }

    @Test(arguments: [
        (CGPoint(x: 3, y: 100), PaneLayout.Landing.along(.left)),
        (CGPoint(x: 150, y: 398), .along(.down)),
        (CGPoint(x: 40, y: 200), .beside(0, .left)),
        (CGPoint(x: 260, y: 200), .beside(0, .right)),
        (CGPoint(x: 150, y: 340), .beside(0, .down)),
        (CGPoint(x: 150, y: 200), .on(0)),
        (CGPoint(x: 150, y: 20), .on(0)),
        (CGPoint(x: 330, y: 200), .beside(1, .left)),
    ])
    func readsWhereSomethingIsDragged(_ point: CGPoint, _ landing: PaneLayout.Landing) {
        var layout = PaneLayout()
        layout.split(0, towards: .right)
        let window = CGRect(x: 0, y: 0, width: 608, height: 400)

        #expect(layout.landing(at: point, in: window, gap: 8, header: 36, smallest: CGSize(width: 100, height: 100)) == landing)
        #expect(layout.landing(at: point, in: window, gap: 8, header: 36, smallest: CGSize(width: 900, height: 900)) == {
            if case .beside(let pane, _) = landing { .on(pane) } else { landing }
        }())
    }

    @Test func nothingLandsOutsideTheWindow() {
        let point = CGPoint(x: -40, y: 20)
        #expect(PaneLayout().landing(at: point, in: bounds, gap: 8, header: 36, smallest: .zero) == nil)
    }
}
