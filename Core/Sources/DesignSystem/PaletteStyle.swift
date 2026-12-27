import Appearance
import SwiftUI

/// A colour named by its job, so a view never holds one of its own:
/// `.foregroundStyle(.palette(\.pen))`.
public struct PaletteStyle: ShapeStyle {
    let color: KeyPath<Palette, HexColor> & Sendable

    public func resolve(in environment: EnvironmentValues) -> Color {
        Color(environment.palette[keyPath: color])
    }
}

extension ShapeStyle where Self == PaletteStyle {
    public static func palette(_ color: KeyPath<Palette, HexColor> & Sendable) -> PaletteStyle {
        PaletteStyle(color: color)
    }
}

extension View {
    /// Lays a list on the palette's surface instead of the system's grouped background.
    public func onSurface() -> some View {
        scrollContentBackground(.hidden).background(.palette(\.surface))
    }

    /// Goes on the rows of such a list that should look lifted off the surface.
    public func raisedRows() -> some View {
        listRowBackground(Rectangle().fill(.palette(\.raised)))
    }
}

extension EnvironmentValues {
    @Entry public var palette = PaletteCollection.dark
}

extension Color {
    public init(_ color: HexColor) {
        self.init(.sRGB, red: color.red, green: color.green, blue: color.blue)
    }
}
