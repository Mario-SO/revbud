import Appearance
import Testing

struct AccentTests {
    private static let colors = Accent.presets.map(\.color) + [
        .white, .black,
        HexColor("#0000FF"), HexColor("#FFFF00"), HexColor("#808080"), HexColor("#3B82F6"), HexColor("#DD6B20"),
    ].compactMap(\.self)

    @Test(arguments: PaletteCollection.all)
    func canBeSeenOnEveryPalette(_ palette: Palette) {
        for color in Self.colors {
            let marked = Accent.color(color).applied(to: palette)

            #expect(marked.pen.contrast(with: palette.background) >= 3, "\(color.text)")
            #expect(marked.pen.contrast(with: palette.surface) >= 3, "\(color.text)")
            #expect(marked.onPen.contrast(with: marked.pen) >= 4.5, "\(color.text)")
        }
    }

    @Test func leavesAColourThatCanBeSeenAlone() throws {
        let amber = try #require(HexColor("#F5C451"))
        #expect(PaletteCollection.dark.withPen(amber).pen == amber)
    }

    @Test func changesOnlyThePen() {
        let paper = PaletteCollection.light
        let marked = paper.withPen(.black)

        #expect(marked.text == paper.text)
        #expect(marked.added == paper.added)
        #expect(marked.name == paper.name)
    }

    @Test func themesOwnIsThePaletteAsItCame() {
        #expect(Accent.themesOwn.applied(to: PaletteCollection.light) == PaletteCollection.light)
    }

    @Test(arguments: [Accent.themesOwn, .color(.white)] + Accent.presets.map { .color($0.color) })
    func isTheSameAfterBeingKept(_ accent: Accent) {
        #expect(Accent(rawValue: accent.rawValue) == accent)
    }

    @Test func refusesWhatIsNotAColour() {
        #expect(Accent(rawValue: "mauve") == nil)
    }

    @Test func knowsItsPreset() throws {
        let first = try #require(Accent.presets.first)

        #expect(Accent.color(first.color).preset == first)
        #expect(Accent.color(.black).preset == nil)
        #expect(Accent.themesOwn.preset == nil)
    }
}
