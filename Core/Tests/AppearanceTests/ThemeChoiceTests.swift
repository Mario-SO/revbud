import Appearance
import Testing

struct ThemeChoiceTests {
    private let nord: Palette
    private let latte: Palette

    init() throws {
        nord = try #require(PaletteCollection.all.first { $0.name == "Nord" })
        latte = try #require(PaletteCollection.all.first { $0.name == "Catppuccin Latte" })
    }

    @Test(arguments: [true, false])
    func isGraphiteWhateverTheSystemDoes(systemIsDark: Bool) {
        #expect(ThemeChoice().palette(systemIsDark: systemIsDark) == PaletteCollection.dark)
    }

    @Test func aLightThemeStaysLightOnADarkSystem() {
        var choice = ThemeChoice()
        choice.choose(latte)

        #expect(choice.palette(systemIsDark: true) == latte)
        #expect(choice.isChosen(latte))
        #expect(!choice.isChosen(PaletteCollection.dark))
    }

    @Test func matchingTheSystemKeepsOneThemeForEach() {
        var choice = ThemeChoice()
        choice.setMatchesSystem(true, systemIsDark: false)
        choice.choose(nord)
        choice.choose(latte)

        #expect(choice.palette(systemIsDark: true) == nord)
        #expect(choice.palette(systemIsDark: false) == latte)
        #expect(choice.isChosen(nord) && choice.isChosen(latte))
    }

    @Test func matchingTheSystemKeepsTheCurrentThemeInItsPlace() {
        var choice = ThemeChoice()
        choice.choose(nord)
        choice.setMatchesSystem(true, systemIsDark: false)

        #expect(choice.dark == nord)
        #expect(choice.palette(systemIsDark: false) == PaletteCollection.light)
    }

    @Test func noLongerMatchingKeepsWhatIsOnScreen() {
        var choice = ThemeChoice()
        choice.setMatchesSystem(true, systemIsDark: false)
        choice.choose(latte)
        choice.setMatchesSystem(false, systemIsDark: false)

        #expect(choice.palette(systemIsDark: true) == latte)
    }

    @Test func givesTheThemeTheAccent() {
        var choice = ThemeChoice()
        choice.accent = .color(.white)

        #expect(choice.palette(systemIsDark: true).pen == .white)
    }

    @Test func aNameThatMeansNothingGivesWayToTheDefault() {
        let choice = ThemeChoice(
            matchesSystem: true, single: "Gone", light: "Nord", dark: "Gone", accent: .themesOwn
        )

        #expect(choice.single == PaletteCollection.dark)
        #expect(choice.light == PaletteCollection.light)
        #expect(choice.dark == PaletteCollection.dark)
    }
}
