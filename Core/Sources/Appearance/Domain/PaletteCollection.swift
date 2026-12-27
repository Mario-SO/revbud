import Foundation

/// The palettes that come with the app. Each is one JSON file in `Resources/Palettes`, in the
/// same format a person would write their own.
///
/// They follow well-known themes. Where one of those has a colour too faint to read (WCAG asks
/// for a contrast of 4.5), it is a little lighter or darker here than in the original.
public enum PaletteCollection {
    /// revbud's own two first, then the rest by name.
    public static let all: [Palette] = {
        let files = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "Palettes") ?? []
        let palettes = files
            .compactMap { try? JSONDecoder().decode(Palette.self, from: Data(contentsOf: $0)) }
            .sorted { $0.name < $1.name }

        return palettes.filter { ownNames.contains($0.name) } + palettes.filter { !ownNames.contains($0.name) }
    }()

    public static let dark = named("Graphite")
    public static let light = named("Paper")

    private static let ownNames = ["Graphite", "Paper"]

    private static func named(_ name: String) -> Palette {
        guard let palette = all.first(where: { $0.name == name }) else {
            preconditionFailure("The \(name) palette is missing from the app.")
        }
        return palette
    }
}
