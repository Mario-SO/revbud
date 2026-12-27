import Foundation

/// The palettes that come with the app. Each is one JSON file in `Resources/Palettes`, in the
/// same format a person would write their own.
public enum PaletteCollection {
    public static let all: [Palette] = {
        let files = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "Palettes") ?? []

        return files
            .compactMap { try? JSONDecoder().decode(Palette.self, from: Data(contentsOf: $0)) }
            .sorted { $0.name < $1.name }
    }()

    public static let dark = named("Graphite")
    public static let light = named("Paper")

    private static func named(_ name: String) -> Palette {
        guard let palette = all.first(where: { $0.name == name }) else {
            preconditionFailure("The \(name) palette is missing from the app.")
        }
        return palette
    }
}
