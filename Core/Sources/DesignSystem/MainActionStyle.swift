import Appearance
import SwiftUI

/// The one button on a screen that moves the review forward: open, comment, save, copy.
///
/// It is the only control drawn in the palette's `pen`. Everything else keeps the neutral tint
/// from `usesPreferredPalette()`.
public struct MainActionStyle: PrimitiveButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        MainAction(configuration: configuration)
    }
}

extension PrimitiveButtonStyle where Self == MainActionStyle {
    public static var mainAction: MainActionStyle { MainActionStyle() }
}

private struct MainAction: View {
    let configuration: PrimitiveButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        if isEnabled {
            button(label: appearsActive ? \.onPen : \.text)
                .buttonStyle(.borderedProminent)
                .tint(PaletteStyle.palette(\.pen))
        } else {
            button(label: \.secondaryText)
                .buttonStyle(.bordered)
        }
    }

    /// The system swaps the pen for grey in an inactive window, so the label can't always be
    /// the colour that goes on the pen.
    private func button(label color: KeyPath<Palette, HexColor> & Sendable) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .fontWeight(.semibold)
                .foregroundStyle(.palette(color))
        }
    }
}
