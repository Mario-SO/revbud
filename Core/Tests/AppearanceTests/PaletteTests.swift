import Appearance
import Foundation
import Testing

struct PaletteTests {
    @Test func comesWithEveryPalette() {
        #expect(PaletteCollection.all.map(\.name) == [
            "Catppuccin Mocha", "Graphite", "Gruvbox", "Paper", "Tokyo Night",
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
        #expect(palette.onPen.contrast(with: palette.pen) >= 4.5)
    }

    @Test func refusesAColourItCannotRead() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([HexColor].self, from: Data(##"["blue"]"##.utf8))
        }
    }
}
