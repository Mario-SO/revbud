import Appearance
import Foundation
import Testing

struct PaletteTests {
    @Test func comesWithEveryPalette() {
        #expect(PaletteCollection.all.map(\.name) == [
            "GitHub Light", "Graphite",
            "Ayu Dark", "Ayu Light", "Ayu Mirage", "Catppuccin Latte", "Catppuccin Mocha", "Dracula",
            "Everforest Dark", "Everforest Light", "GitHub Dark", "Gruvbox Dark", "Gruvbox Light",
            "Kanagawa", "Light Owl", "Monokai", "Night Owl", "Nord", "One Dark", "One Light",
            "Palenight", "Rosé Pine", "Rosé Pine Dawn", "Solarized Dark", "Solarized Light",
            "Tokyo Night", "Tokyo Night Day", "Vesper",
        ])
    }

    @Test(arguments: PaletteCollection.all)
    func canBeRead(_ palette: Palette) {
        let onBackground = SyntaxRole.allCases.map(palette.color(for:)) + [palette.text, palette.secondaryText]

        for color in onBackground {
            #expect(color.contrast(with: palette.background) >= 4.5)
        }
        for color in [palette.text, palette.secondaryText, palette.added, palette.removed] {
            #expect(color.contrast(with: palette.surface) >= 4.5)
        }
        for color in [palette.text, palette.secondaryText] {
            #expect(color.contrast(with: palette.raised) >= 4.5)
        }
        #expect(palette.onPen.contrast(with: palette.pen) >= 4.5)
    }

    @Test(arguments: PaletteCollection.all)
    func hasAPenThatShowsAndIsNotAChange(_ palette: Palette) {
        #expect(palette.pen.contrast(with: palette.background) >= 3)
        #expect(palette.pen != palette.added)
        #expect(palette.pen != palette.removed)
    }

    @Test func refusesAColourItCannotRead() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([HexColor].self, from: Data(##"["blue"]"##.utf8))
        }
    }

    @Test func writesAColourTheWayItReadsIt() {
        #expect(HexColor("#8bd3f2")?.text == "#8BD3F2")
    }
}
