import Appearance
import Foundation
import Testing

struct PaletteTests {
    @Test func comesWithEveryPalette() {
        #expect(PaletteCollection.all.map(\.name) == [
            "GitHub Light", "Graphite",
            "Alucard", "Andromeda", "Ayu Dark", "Ayu Light", "Bluloco Light", "Catppuccin Latte",
            "Catppuccin Mocha", "Dracula", "Eva Light", "GitHub Dark", "Gruvbox Dark",
            "Gruvbox Light", "Kanagawa", "Kanagawa Lotus", "Material", "Material Lighter",
            "Min Light", "Monokai", "Night Owl", "Noctis Lux", "Nord", "One Dark", "One Light",
            "Quiet Light", "Solarized Dark", "Solarized Light", "SynthWave '84", "Tokyo Night",
            "Tokyo Night Day", "VS Code Dark", "VS Code Light", "Vesper",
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
